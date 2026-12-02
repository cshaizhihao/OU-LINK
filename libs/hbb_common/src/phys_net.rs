//! Physical network interface discovery and socket binding (`IP_UNICAST_IF` / `IP_BOUND_IF`).
//!
//! Keeps OU LINK signaling, P2P hole-punching, WebRTC, and relay traffic pinned to the real
//! physical network adapter so toggling proxy software (Clash Verge, Mihomo, Sing-box, Surge,
//! v2rayN, WireGuard TUN/TAP, or system proxy) on the remote host never drops the session.

use std::{
    net::{IpAddr, Ipv4Addr, SocketAddr},
    sync::Mutex,
    time::{Duration, Instant},
};

use crate::config::Config;

const CACHE_TTL: Duration = Duration::from_secs(2);

struct CachedPhysNic {
    updated_at: Instant,
    v4_if_index: Option<u32>,
    v6_if_index: Option<u32>,
    /// (subnet_network_u32_host_order, netmask_u32_host_order, if_index)
    local_v4_subnets: Vec<(u32, u32, u32)>,
}

lazy_static::lazy_static! {
    static ref PHYS_NIC_CACHE: Mutex<Option<CachedPhysNic>> = Mutex::new(None);
}

/// Returns `true` if an adapter name, alias, or description belongs to a proxy TUN/TAP or
/// virtual tunnel interface rather than a physical/VM NIC.
pub fn is_virtual_or_proxy_interface_name(name: &str) -> bool {
    let lower = name.trim().to_ascii_lowercase();
    if lower.is_empty() {
        return false;
    }

    const PREFIXES: &[&str] = &[
        "lo",
        "utun",
        "tun",
        "tap",
        "ppp",
        "pptp",
        "l2tp",
        "ipsec",
        "gif",
        "stf",
        "awdl",
        "llw",
        "anpi",
        "bridge",
        "docker",
        "br-",
        "veth",
        "virbr",
        "vmnet",
        "vboxnet",
        "wg",
        "tailscale",
        "zt",
    ];
    for p in PREFIXES {
        if lower == *p || lower.starts_with(p) {
            // Avoid false-matching words like "ethernet" or "en0" (none start with the above).
            if *p == "tun" && lower.starts_with("tungsten") {
                continue;
            }
            return true;
        }
    }

    const KEYWORDS: &[&str] = &[
        "wintun",
        "meta",
        "mihomo",
        "clash",
        "sing-box",
        "singbox",
        "surge",
        "v2ray",
        "xray",
        "nekoray",
        "nekobox",
        "hiddify",
        "shadowrocket",
        "quantumult",
        "loon",
        "tap-windows",
        "openvpn",
        "wireguard",
        "cloudflare warp",
        "tailscale",
        "zerotier",
        "loopback",
        "teredo",
        "isatap",
        "6to4",
        "iphttps",
        "wi-fi direct",
        "wan miniport",
    ];
    for kw in KEYWORDS {
        if lower == *kw || lower.contains(kw) {
            return true;
        }
    }
    false
}

/// Returns `true` if `ip` is in `198.18.0.0/15`, commonly used by Clash/Mihomo/Surge/Sing-box
/// TUN interfaces and Fake-IP pools.
#[inline]
pub fn is_proxy_tun_ipv4(ip: Ipv4Addr) -> bool {
    let oct = ip.octets();
    oct[0] == 198 && (oct[1] == 18 || oct[1] == 19)
}

/// Force a refresh on the next lookup (e.g. after a link switch).
pub fn invalidate_cache() {
    if let Ok(mut guard) = PHYS_NIC_CACHE.lock() {
        *guard = None;
    }
}

fn get_cached_or_refresh() -> (Option<u32>, Option<u32>, Vec<(u32, u32, u32)>) {
    if let Ok(mut guard) = PHYS_NIC_CACHE.lock() {
        if let Some(cached) = guard.as_ref() {
            if cached.updated_at.elapsed() < CACHE_TTL {
                return (
                    cached.v4_if_index,
                    cached.v6_if_index,
                    cached.local_v4_subnets.clone(),
                );
            }
        }
        let fresh = detect_physical_nic();
        let out = (
            fresh.v4_if_index,
            fresh.v6_if_index,
            fresh.local_v4_subnets.clone(),
        );
        *guard = Some(fresh);
        return out;
    }
    let fresh = detect_physical_nic();
    (fresh.v4_if_index, fresh.v6_if_index, fresh.local_v4_subnets)
}

/// Selects the physical interface index for an outbound socket, or `None` when the OS default
/// routing should be preserved (e.g. loopback, explicit SOCKS proxy, or Tailscale overlay target).
pub fn select_if_index_for_target(is_ipv4: bool, remote: Option<SocketAddr>) -> Option<u32> {
    if Config::get_socks().is_some() {
        return None;
    }
    if Config::get_option("disable-physical-nic-bind") == "Y" {
        return None;
    }

    if let Some(addr) = remote {
        match addr.ip() {
            IpAddr::V4(v4) => {
                let oct = v4.octets();
                if v4.is_loopback()
                    || v4.is_unspecified()
                    || v4.is_link_local()
                    || v4.is_multicast()
                    || v4.is_broadcast()
                {
                    return None;
                }
                // Preserve direct overlay routing when user explicitly connects to a Tailscale/CGNAT IP (100.64.0.0/10)
                if oct[0] == 100 && (oct[1] & 0xc0) == 64 {
                    return None;
                }
                // Never bind physical NIC to Fake-IP destinations if someone typed one manually
                if is_proxy_tun_ipv4(v4) {
                    return None;
                }
            }
            IpAddr::V6(v6) => {
                let seg = v6.segments();
                if v6.is_loopback()
                    || v6.is_unspecified()
                    || v6.is_multicast()
                    || (seg[0] & 0xffc0) == 0xfe80
                {
                    return None;
                }
                // Tailscale IPv6 ULA prefix fd7a:115c:a1e0::/48
                if seg[0] == 0xfd7a && seg[1] == 0x115c && seg[2] == 0xa1e0 {
                    return None;
                }
            }
        }
    }

    let (v4_idx, v6_idx, subnets) = get_cached_or_refresh();

    if let Some(SocketAddr::V4(v4)) = remote {
        let target_u32 = u32::from(*v4.ip());
        for (net_u32, mask_u32, sub_idx) in &subnets {
            if *mask_u32 != 0 && (target_u32 & *mask_u32) == *net_u32 {
                return Some(*sub_idx);
            }
        }
    }

    if is_ipv4 {
        v4_idx
    } else {
        v6_idx.or(v4_idx)
    }
}

pub fn bind_tcp_socket_to_physical(socket: &tokio::net::TcpSocket, remote: Option<SocketAddr>) {
    let is_ipv4 = match remote {
        Some(a) => a.is_ipv4(),
        None => socket.local_addr().map(|a| a.is_ipv4()).unwrap_or(true),
    };
    if let Some(if_index) = select_if_index_for_target(is_ipv4, remote) {
        #[cfg(unix)]
        {
            use std::os::unix::io::AsRawFd;
            bind_raw_fd(socket.as_raw_fd(), is_ipv4, if_index);
        }
        #[cfg(windows)]
        {
            use std::os::windows::io::AsRawSocket;
            bind_raw_win_socket(socket.as_raw_socket(), is_ipv4, if_index);
        }
    }
}

pub fn bind_tokio_udp_to_physical(socket: &tokio::net::UdpSocket, remote: Option<SocketAddr>) {
    let is_ipv4 = match remote {
        Some(a) => a.is_ipv4(),
        None => socket.local_addr().map(|a| a.is_ipv4()).unwrap_or(true),
    };
    if let Some(if_index) = select_if_index_for_target(is_ipv4, remote) {
        #[cfg(unix)]
        {
            use std::os::unix::io::AsRawFd;
            bind_raw_fd(socket.as_raw_fd(), is_ipv4, if_index);
        }
        #[cfg(windows)]
        {
            use std::os::windows::io::AsRawSocket;
            bind_raw_win_socket(socket.as_raw_socket(), is_ipv4, if_index);
        }
    }
}

pub fn bind_socket2_to_physical(
    socket: &socket2::Socket,
    is_ipv4: bool,
    remote: Option<SocketAddr>,
) {
    if let Some(if_index) = select_if_index_for_target(is_ipv4, remote) {
        #[cfg(unix)]
        {
            use std::os::unix::io::AsRawFd;
            bind_raw_fd(socket.as_raw_fd(), is_ipv4, if_index);
        }
        #[cfg(windows)]
        {
            use std::os::windows::io::AsRawSocket;
            bind_raw_win_socket(socket.as_raw_socket(), is_ipv4, if_index);
        }
    }
}

#[cfg(target_os = "macos")]
fn bind_raw_fd(fd: std::os::unix::io::RawFd, is_ipv4: bool, if_index: u32) {
    if if_index == 0 {
        return;
    }
    const IP_BOUND_IF: libc::c_int = 25;
    const IPV6_BOUND_IF: libc::c_int = 125;
    let idx = if_index as libc::c_uint;
    let (level, opt) = if is_ipv4 {
        (libc::IPPROTO_IP, IP_BOUND_IF)
    } else {
        (libc::IPPROTO_IPV6, IPV6_BOUND_IF)
    };
    let rc = unsafe {
        libc::setsockopt(
            fd,
            level,
            opt,
            &idx as *const _ as *const libc::c_void,
            std::mem::size_of::<libc::c_uint>() as libc::socklen_t,
        )
    };
    if rc != 0 {
        log::debug!(
            "phys_net: macOS setsockopt(if_index={}, ipv4={}) returned {}",
            if_index,
            is_ipv4,
            std::io::Error::last_os_error()
        );
    }
}

#[cfg(all(unix, not(target_os = "macos")))]
fn bind_raw_fd(_fd: std::os::unix::io::RawFd, _is_ipv4: bool, _if_index: u32) {
    // Unprivileged Linux/Android processes cannot call SO_BINDTODEVICE without CAP_NET_RAW;
    // safe no-op on non-macOS Unix targets.
}

#[cfg(windows)]
fn bind_raw_win_socket(sock: std::os::windows::io::RawSocket, is_ipv4: bool, if_index: u32) {
    if if_index == 0 {
        return;
    }
    const IPPROTO_IP: i32 = 0;
    const IPPROTO_IPV6: i32 = 41;
    const IP_UNICAST_IF: i32 = 31;
    const IPV6_UNICAST_IF: i32 = 31;

    #[link(name = "ws2_32")]
    extern "system" {
        fn setsockopt(s: usize, level: i32, optname: i32, optval: *const u8, optlen: i32) -> i32;
    }

    // Per Winsock2 spec: IP_UNICAST_IF requires network byte order, IPV6_UNICAST_IF requires host byte order.
    let (level, opt, val_bytes) = if is_ipv4 {
        (IPPROTO_IP, IP_UNICAST_IF, if_index.to_be_bytes())
    } else {
        (IPPROTO_IPV6, IPV6_UNICAST_IF, if_index.to_ne_bytes())
    };
    let rc = unsafe { setsockopt(sock as usize, level, opt, val_bytes.as_ptr(), 4) };
    if rc != 0 {
        log::debug!(
            "phys_net: Windows setsockopt(if_index={}, ipv4={}) failed: {}",
            if_index,
            is_ipv4,
            std::io::Error::last_os_error()
        );
    }
}

#[cfg(target_os = "macos")]
fn detect_physical_nic() -> CachedPhysNic {
    use std::ffi::{CStr, CString};
    use std::process::Command;

    let mut local_v4_subnets = Vec::new();
    let mut fallback_en_idx: Option<u32> = None;

    unsafe {
        let mut ifap: *mut libc::ifaddrs = std::ptr::null_mut();
        if libc::getifaddrs(&mut ifap) == 0 && !ifap.is_null() {
            let mut cur = ifap;
            while !cur.is_null() {
                let ifa = &*cur;
                if !ifa.ifa_name.is_null() && !ifa.ifa_addr.is_null() {
                    let flags = ifa.ifa_flags as i32;
                    let is_up = (flags & libc::IFF_UP) != 0 && (flags & libc::IFF_RUNNING) != 0;
                    let is_loopback = (flags & libc::IFF_LOOPBACK) != 0;
                    let is_ptp = (flags & libc::IFF_POINTOPOINT) != 0;
                    let name = CStr::from_ptr(ifa.ifa_name).to_string_lossy().into_owned();

                    if is_up
                        && !is_loopback
                        && !is_ptp
                        && !is_virtual_or_proxy_interface_name(&name)
                        && (*ifa.ifa_addr).sa_family as i32 == libc::AF_INET
                    {
                        let sin = &*(ifa.ifa_addr as *const libc::sockaddr_in);
                        let ip = Ipv4Addr::from(u32::from_be(sin.sin_addr.s_addr));
                        if !ip.is_loopback() && !ip.is_link_local() && !is_proxy_tun_ipv4(ip) {
                            let idx = libc::if_nametoindex(ifa.ifa_name);
                            if idx > 0 {
                                if fallback_en_idx.is_none() && name.starts_with("en") {
                                    fallback_en_idx = Some(idx);
                                }
                                if !ifa.ifa_netmask.is_null()
                                    && (*ifa.ifa_netmask).sa_family as i32 == libc::AF_INET
                                {
                                    let mask_sin = &*(ifa.ifa_netmask as *const libc::sockaddr_in);
                                    let mask_u32 = u32::from_be(mask_sin.sin_addr.s_addr);
                                    let ip_u32 = u32::from(ip);
                                    if mask_u32 != 0 && mask_u32 != 0xffff_ffff {
                                        local_v4_subnets.push((ip_u32 & mask_u32, mask_u32, idx));
                                    }
                                }
                            }
                        }
                    }
                }
                cur = ifa.ifa_next;
            }
            libc::freeifaddrs(ifap);
        }
    }

    // Inspect macOS IPv4 routing table for non-TUN `default` gateway interface (e.g. `en0`)
    let mut routed_idx: Option<u32> = None;
    if let Ok(out) = Command::new("/usr/sbin/netstat")
        .args(["-rn", "-f", "inet"])
        .output()
    {
        if let Ok(text) = String::from_utf8(out.stdout) {
            for line in text.lines() {
                let cols: Vec<&str> = line.split_whitespace().collect();
                if cols.len() >= 4 && cols[0] == "default" {
                    // Netif is column 3 on modern macOS (`Destination Gateway Flags Netif [Expire]`)
                    for candidate in cols.iter().skip(3) {
                        if candidate
                            .chars()
                            .next()
                            .map(|c| c.is_ascii_alphabetic())
                            .unwrap_or(false)
                            && !is_virtual_or_proxy_interface_name(candidate)
                        {
                            if let Ok(c_name) = CString::new(*candidate) {
                                let idx = unsafe { libc::if_nametoindex(c_name.as_ptr()) };
                                if idx > 0 {
                                    routed_idx = Some(idx);
                                    break;
                                }
                            }
                        }
                    }
                    if routed_idx.is_some() {
                        break;
                    }
                }
            }
        }
    }

    let chosen = routed_idx.or(fallback_en_idx);
    CachedPhysNic {
        updated_at: Instant::now(),
        v4_if_index: chosen,
        v6_if_index: chosen,
        local_v4_subnets,
    }
}

#[cfg(windows)]
fn detect_physical_nic() -> CachedPhysNic {
    #[repr(C)]
    #[derive(Clone, Copy)]
    struct MibIpForwardRow {
        dw_forward_dest: u32,
        dw_forward_mask: u32,
        dw_forward_policy: u32,
        dw_forward_next_hop: u32,
        dw_forward_if_index: u32,
        dw_forward_type: u32,
        dw_forward_proto: u32,
        dw_forward_age: u32,
        dw_forward_next_hop_as: u32,
        dw_forward_metric1: u32,
        dw_forward_metric2: u32,
        dw_forward_metric3: u32,
        dw_forward_metric4: u32,
        dw_forward_metric5: u32,
    }

    #[repr(C)]
    struct MibIfRow {
        wsz_name: [u16; 256],
        dw_index: u32,
        dw_type: u32,
        dw_mtu: u32,
        dw_speed: u32,
        dw_phys_addr_len: u32,
        b_phys_addr: [u8; 8],
        dw_admin_status: u32,
        dw_oper_status: u32,
        dw_last_change: u32,
        dw_in_octets: u32,
        dw_in_ucast_pkts: u32,
        dw_in_nucast_pkts: u32,
        dw_in_discards: u32,
        dw_in_errors: u32,
        dw_in_unknown_protos: u32,
        dw_out_octets: u32,
        dw_out_ucast_pkts: u32,
        dw_out_nucast_pkts: u32,
        dw_out_discards: u32,
        dw_out_errors: u32,
        dw_out_qlen: u32,
        dw_descr_len: u32,
        b_descr: [u8; 256],
    }

    #[repr(C)]
    #[derive(Clone, Copy)]
    struct MibIpAddrRow {
        dw_addr: u32,
        dw_index: u32,
        dw_mask: u32,
        dw_bcast_addr: u32,
        dw_reasm_size: u32,
        unused1: u16,
        w_type: u16,
    }

    #[link(name = "iphlpapi")]
    extern "system" {
        fn GetIpForwardTable(p_table: *mut u8, pdw_size: *mut u32, b_order: i32) -> u32;
        fn GetIfEntry(p_if_row: *mut MibIfRow) -> u32;
        fn GetIpAddrTable(p_table: *mut u8, pdw_size: *mut u32, b_order: i32) -> u32;
        fn ConvertInterfaceIndexToLuid(if_index: u32, if_luid: *mut u64) -> u32;
        fn ConvertInterfaceLuidToAlias(
            if_luid: *const u64,
            if_alias: *mut u16,
            length: usize,
        ) -> u32;
    }

    const NO_ERROR: u32 = 0;
    const ERROR_INSUFFICIENT_BUFFER: u32 = 122;
    const MIB_IF_TYPE_ETHERNET: u32 = 6;
    const IF_TYPE_IEEE80211: u32 = 71;
    const MIB_IF_TYPE_PPP: u32 = 23;
    const MIB_IF_TYPE_LOOPBACK: u32 = 24;
    const IF_TYPE_PROP_VIRTUAL: u32 = 53;
    const IF_TYPE_TUNNEL: u32 = 131;

    fn get_if_alias(if_index: u32) -> String {
        unsafe {
            let mut luid: u64 = 0;
            if ConvertInterfaceIndexToLuid(if_index, &mut luid) != NO_ERROR {
                return String::new();
            }
            let mut buf = [0u16; 257];
            if ConvertInterfaceLuidToAlias(&luid, buf.as_mut_ptr(), buf.len()) != NO_ERROR {
                return String::new();
            }
            let end = buf.iter().position(|&c| c == 0).unwrap_or(buf.len());
            String::from_utf16_lossy(&buf[..end])
        }
    }

    fn is_physical_win_if(if_index: u32, tun_if_indices: &[u32]) -> Option<bool> {
        if if_index == 0 || tun_if_indices.contains(&if_index) {
            return None;
        }
        unsafe {
            let mut row: MibIfRow = std::mem::zeroed();
            row.dw_index = if_index;
            if GetIfEntry(&mut row) != NO_ERROR {
                return None;
            }
            // Reject loopback, PPP, prop-virtual (Wintun/Meta/Mihomo), and tunnels
            if matches!(
                row.dw_type,
                MIB_IF_TYPE_LOOPBACK | MIB_IF_TYPE_PPP | IF_TYPE_PROP_VIRTUAL | IF_TYPE_TUNNEL
            ) {
                return None;
            }
            // Must be operationally connected/operational (4 = CONNECTED, 5 = OPERATIONAL)
            if row.dw_oper_status < 4 {
                return None;
            }
            let dlen = (row.dw_descr_len as usize).min(row.b_descr.len());
            let descr = String::from_utf8_lossy(&row.b_descr[..dlen])
                .trim_end_matches('\0')
                .to_string();
            let alias = get_if_alias(if_index);
            if is_virtual_or_proxy_interface_name(&descr)
                || is_virtual_or_proxy_interface_name(&alias)
            {
                return None;
            }
            let is_preferred_l2 = (row.dw_type == MIB_IF_TYPE_ETHERNET
                || row.dw_type == IF_TYPE_IEEE80211)
                && row.dw_phys_addr_len == 6;
            Some(is_preferred_l2)
        }
    }

    // 1. Read IPv4 address table to identify local subnets and flag any 198.18.0.0/15 TUN adapters
    let mut local_v4_subnets = Vec::new();
    let mut tun_if_indices = Vec::new();
    let mut addr_entries: Vec<(Ipv4Addr, u32, u32)> = Vec::new();
    unsafe {
        let mut size: u32 = 0;
        if GetIpAddrTable(std::ptr::null_mut(), &mut size, 0) == ERROR_INSUFFICIENT_BUFFER
            && size > 4
            && size <= 1024 * 1024
        {
            let mut buf = vec![0u8; size as usize];
            if GetIpAddrTable(buf.as_mut_ptr(), &mut size, 0) == NO_ERROR {
                let count = u32::from_ne_bytes([buf[0], buf[1], buf[2], buf[3]]) as usize;
                let row_size = std::mem::size_of::<MibIpAddrRow>();
                let max_rows = (buf.len().saturating_sub(4)) / row_size;
                let rows_ptr = buf.as_ptr().add(4) as *const MibIpAddrRow;
                for i in 0..count.min(max_rows) {
                    let r = rows_ptr.add(i).read_unaligned();
                    let ip = Ipv4Addr::from(u32::from_be(r.dw_addr));
                    let mask = u32::from_be(r.dw_mask);
                    if is_proxy_tun_ipv4(ip) {
                        tun_if_indices.push(r.dw_index);
                    } else if !ip.is_loopback() && !ip.is_unspecified() && !ip.is_link_local() {
                        addr_entries.push((ip, mask, r.dw_index));
                    }
                }
            }
        }
    }

    for (ip, mask, if_idx) in &addr_entries {
        if is_physical_win_if(*if_idx, &tun_if_indices).is_some()
            && *mask != 0
            && *mask != 0xffff_ffff
        {
            let ip_u32 = u32::from(*ip);
            local_v4_subnets.push((ip_u32 & *mask, *mask, *if_idx));
        }
    }

    // 2. Inspect IPv4 routing table specifically for exact 0.0.0.0/0 default routes
    // (automatically ignores Clash/Sing-box 0.0.0.0/1 & 128.0.0.0/1 split routes!)
    let mut best_l2: Option<(u32, u32)> = None; // (metric, if_index)
    let mut best_other: Option<(u32, u32)> = None;

    unsafe {
        let mut size: u32 = 0;
        if GetIpForwardTable(std::ptr::null_mut(), &mut size, 0) == ERROR_INSUFFICIENT_BUFFER
            && size > 4
            && size <= 2 * 1024 * 1024
        {
            let mut buf = vec![0u8; size as usize];
            if GetIpForwardTable(buf.as_mut_ptr(), &mut size, 0) == NO_ERROR {
                let count = u32::from_ne_bytes([buf[0], buf[1], buf[2], buf[3]]) as usize;
                let row_size = std::mem::size_of::<MibIpForwardRow>();
                let max_rows = (buf.len().saturating_sub(4)) / row_size;
                let rows_ptr = buf.as_ptr().add(4) as *const MibIpForwardRow;
                for i in 0..count.min(max_rows) {
                    let r = rows_ptr.add(i).read_unaligned();
                    // Only genuine 0.0.0.0/0 default gateway routes
                    if r.dw_forward_dest == 0 && r.dw_forward_mask == 0 {
                        let next_hop = Ipv4Addr::from(u32::from_be(r.dw_forward_next_hop));
                        if is_proxy_tun_ipv4(next_hop) {
                            continue;
                        }
                        if let Some(is_l2) = is_physical_win_if(r.dw_forward_if_index, &tun_if_indices)
                        {
                            let candidate = (r.dw_forward_metric1, r.dw_forward_if_index);
                            if is_l2 {
                                if best_l2.map_or(true, |(m, _)| candidate.0 < m) {
                                    best_l2 = Some(candidate);
                                }
                            } else if best_other.map_or(true, |(m, _)| candidate.0 < m) {
                                best_other = Some(candidate);
                            }
                        }
                    }
                }
            }
        }
    }

    let chosen = best_l2
        .map(|(_, idx)| idx)
        .or_else(|| best_other.map(|(_, idx)| idx))
        .or_else(|| {
            // Fallback: pick first physical L2 interface with a valid non-TUN IPv4 address
            for (_, _, idx) in &addr_entries {
                if is_physical_win_if(*idx, &tun_if_indices) == Some(true) {
                    return Some(*idx);
                }
            }
            None
        });

    CachedPhysNic {
        updated_at: Instant::now(),
        v4_if_index: chosen,
        v6_if_index: chosen,
        local_v4_subnets,
    }
}

#[cfg(not(any(target_os = "macos", windows)))]
fn detect_physical_nic() -> CachedPhysNic {
    CachedPhysNic {
        updated_at: Instant::now(),
        v4_if_index: None,
        v6_if_index: None,
        local_v4_subnets: Vec::new(),
    }
}

fn extract_domain_name(target: &str) -> Option<&str> {
    let trimmed = target.trim();
    if trimmed.is_empty() || trimmed.starts_with('[') {
        return None;
    }
    let host = match trimmed.rsplit_once(':') {
        Some((h, p)) if !h.contains(':') && p.chars().all(|c| c.is_ascii_digit()) => h,
        _ => trimmed,
    };
    if host.is_empty() || host.parse::<IpAddr>().is_ok() || !host.contains('.') {
        return None;
    }
    Some(host.trim_end_matches('.'))
}

fn build_dns_a_query(domain: &str, tx_id: u16) -> Option<Vec<u8>> {
    if domain.is_empty() || domain.len() > 253 {
        return None;
    }
    let mut pkt = Vec::with_capacity(64);
    pkt.extend_from_slice(&tx_id.to_be_bytes());
    pkt.extend_from_slice(&0x0100u16.to_be_bytes()); // standard query, RD=1
    pkt.extend_from_slice(&1u16.to_be_bytes()); // QDCOUNT=1
    pkt.extend_from_slice(&0u16.to_be_bytes()); // ANCOUNT=0
    pkt.extend_from_slice(&0u16.to_be_bytes()); // NSCOUNT=0
    pkt.extend_from_slice(&0u16.to_be_bytes()); // ARCOUNT=0
    for label in domain.split('.') {
        let b = label.as_bytes();
        if b.is_empty() || b.len() > 63 {
            return None;
        }
        pkt.push(b.len() as u8);
        pkt.extend_from_slice(b);
    }
    pkt.push(0);
    pkt.extend_from_slice(&1u16.to_be_bytes()); // QTYPE = A
    pkt.extend_from_slice(&1u16.to_be_bytes()); // QCLASS = IN
    Some(pkt)
}

fn skip_dns_name(buf: &[u8], mut pos: usize) -> Option<usize> {
    let mut steps = 0usize;
    loop {
        let len = *buf.get(pos)?;
        if len == 0 {
            return Some(pos + 1);
        }
        if (len & 0xC0) == 0xC0 {
            let _ = *buf.get(pos + 1)?;
            return Some(pos + 2);
        }
        if (len & 0xC0) != 0 {
            return None;
        }
        pos = pos.checked_add(1 + len as usize)?;
        if pos > buf.len() {
            return None;
        }
        steps += 1;
        if steps > 64 {
            return None;
        }
    }
}

fn parse_dns_a_response(buf: &[u8], expected_tx_id: u16) -> Vec<Ipv4Addr> {
    let mut out = Vec::new();
    if buf.len() < 12 {
        return out;
    }
    let tx_id = u16::from_be_bytes([buf[0], buf[1]]);
    let flags = u16::from_be_bytes([buf[2], buf[3]]);
    if tx_id != expected_tx_id || (flags & 0x8000) == 0 || (flags & 0x000F) != 0 {
        return out;
    }
    let qd_count = u16::from_be_bytes([buf[4], buf[5]]) as usize;
    let an_count = u16::from_be_bytes([buf[6], buf[7]]) as usize;
    let mut pos = 12usize;
    for _ in 0..qd_count {
        let Some(next) = skip_dns_name(buf, pos) else {
            return out;
        };
        let Some(after_q) = next.checked_add(4) else {
            return out;
        };
        if after_q > buf.len() {
            return out;
        }
        pos = after_q;
    }
    for _ in 0..an_count.min(32) {
        let Some(next) = skip_dns_name(buf, pos) else {
            break;
        };
        let Some(hdr_end) = next.checked_add(10) else {
            break;
        };
        let Some(hdr) = buf.get(next..hdr_end) else {
            break;
        };
        let rtype = u16::from_be_bytes([hdr[0], hdr[1]]);
        let rclass = u16::from_be_bytes([hdr[2], hdr[3]]);
        let rdlen = u16::from_be_bytes([hdr[8], hdr[9]]) as usize;
        let Some(rdata_end) = hdr_end.checked_add(rdlen) else {
            break;
        };
        let Some(rdata) = buf.get(hdr_end..rdata_end) else {
            break;
        };
        if rtype == 1 && rclass == 1 && rdata.len() == 4 {
            let ip = Ipv4Addr::new(rdata[0], rdata[1], rdata[2], rdata[3]);
            if !ip.is_unspecified()
                && !ip.is_loopback()
                && !ip.is_link_local()
                && !is_proxy_tun_ipv4(ip)
                && !out.contains(&ip)
            {
                out.push(ip);
            }
        }
        pos = rdata_end;
    }
    out
}

async fn query_real_ipv4_on_physical_nic(domain: &str) -> Vec<Ipv4Addr> {
    const PUBLIC_DNS: [Ipv4Addr; 3] = [
        Ipv4Addr::new(223, 5, 5, 5),
        Ipv4Addr::new(119, 29, 29, 29),
        Ipv4Addr::new(1, 1, 1, 1),
    ];
    let tx_base = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|d| (d.subsec_nanos() as u16) ^ ((d.as_secs() as u16).rotate_left(5)))
        .unwrap_or(0x4B1D)
        ^ 0x5A3C;
    for (idx, dns_ip) in PUBLIC_DNS.iter().enumerate() {
        let tx_id = tx_base.wrapping_add(idx as u16);
        let Some(query) = build_dns_a_query(domain, tx_id) else {
            return Vec::new();
        };
        let dns_addr = SocketAddr::new(IpAddr::V4(*dns_ip), 53);
        let Ok(sock) = tokio::net::UdpSocket::bind("0.0.0.0:0").await else {
            continue;
        };
        bind_tokio_udp_to_physical(&sock, Some(dns_addr));
        if sock.send_to(&query, dns_addr).await.is_err() {
            continue;
        }
        let mut resp = [0u8; 512];
        if let Ok(Ok((n, _))) =
            tokio::time::timeout(Duration::from_millis(600), sock.recv_from(&mut resp)).await
        {
            let ips = parse_dns_a_response(&resp[..n], tx_id);
            if !ips.is_empty() {
                return ips;
            }
        }
    }
    Vec::new()
}

/// Replaces `198.18.0.0/15` Fake-IP DNS answers with real public IPv4 records queried directly
/// over the physical NIC so stopping or toggling a Fake-IP TUN proxy mid-session never orphans
/// signaling or relay sockets.
pub async fn filter_or_resolve_fake_ip(
    target_display: &str,
    os_addrs: Vec<SocketAddr>,
) -> Vec<SocketAddr> {
    let has_fake_ip = os_addrs
        .iter()
        .any(|a| matches!(a.ip(), IpAddr::V4(v4) if is_proxy_tun_ipv4(v4)));
    if !has_fake_ip {
        return os_addrs;
    }
    if Config::get_socks().is_some() || Config::get_option("disable-physical-nic-bind") == "Y" {
        return os_addrs;
    }
    let Some(port) = os_addrs.first().map(|a| a.port()) else {
        return os_addrs;
    };
    let Some(domain) = extract_domain_name(target_display) else {
        return os_addrs;
    };
    let real_v4 = query_real_ipv4_on_physical_nic(domain).await;
    if real_v4.is_empty() {
        return os_addrs;
    }
    let mut merged: Vec<SocketAddr> = real_v4
        .into_iter()
        .map(|ip| SocketAddr::new(IpAddr::V4(ip), port))
        .collect();
    for a in os_addrs {
        if !matches!(a.ip(), IpAddr::V4(v4) if is_proxy_tun_ipv4(v4)) && !merged.contains(&a) {
            merged.push(a);
        }
    }
    merged
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn filters_proxy_and_tun_interfaces() {
        assert!(is_virtual_or_proxy_interface_name("Meta"));
        assert!(is_virtual_or_proxy_interface_name("Mihomo"));
        assert!(is_virtual_or_proxy_interface_name("Wintun Userspace Tunnel"));
        assert!(is_virtual_or_proxy_interface_name("utun4"));
        assert!(is_virtual_or_proxy_interface_name("sing-box-tun"));
        assert!(is_virtual_or_proxy_interface_name("Clash"));
        assert!(!is_virtual_or_proxy_interface_name("en0"));
        assert!(!is_virtual_or_proxy_interface_name("Ethernet"));
        assert!(!is_virtual_or_proxy_interface_name("Wi-Fi"));
        assert!(!is_virtual_or_proxy_interface_name(
            "Red Hat VirtIO Ethernet Adapter"
        ));
        assert!(!is_virtual_or_proxy_interface_name(
            "Realtek PCIe GbE Family Controller"
        ));
    }

    #[test]
    fn detects_clash_fake_ip_range() {
        assert!(is_proxy_tun_ipv4(Ipv4Addr::new(198, 18, 0, 1)));
        assert!(is_proxy_tun_ipv4(Ipv4Addr::new(198, 19, 255, 254)));
        assert!(!is_proxy_tun_ipv4(Ipv4Addr::new(192, 168, 1, 1)));
        assert!(!is_proxy_tun_ipv4(Ipv4Addr::new(203, 0, 113, 10)));
    }

    #[test]
    fn builds_and_parses_dns_a_packet() {
        assert_eq!(
            extract_domain_name("rs-ny.rustdesk.com:21116"),
            Some("rs-ny.rustdesk.com")
        );
        assert_eq!(extract_domain_name("198.18.0.10:21116"), None);
        let q = build_dns_a_query("rs-ny.rustdesk.com", 0x1234).unwrap();
        let mut resp = Vec::new();
        resp.extend_from_slice(&0x1234u16.to_be_bytes());
        resp.extend_from_slice(&0x8180u16.to_be_bytes());
        resp.extend_from_slice(&1u16.to_be_bytes());
        resp.extend_from_slice(&2u16.to_be_bytes());
        resp.extend_from_slice(&0u16.to_be_bytes());
        resp.extend_from_slice(&0u16.to_be_bytes());
        resp.extend_from_slice(&q[12..]);
        // First answer: Fake-IP 198.18.0.5 (must be filtered out)
        resp.extend_from_slice(&[0xC0, 0x0C, 0, 1, 0, 1, 0, 0, 0, 60, 0, 4, 198, 18, 0, 5]);
        // Second answer: Real public IPv4 203.0.113.25
        resp.extend_from_slice(&[0xC0, 0x0C, 0, 1, 0, 1, 0, 0, 0, 60, 0, 4, 203, 0, 113, 25]);
        assert_eq!(
            parse_dns_a_response(&resp, 0x1234),
            vec![Ipv4Addr::new(203, 0, 113, 25)]
        );
    }
}
