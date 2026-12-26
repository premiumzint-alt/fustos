//! fustctl: เครื่องมือดูสถานะระบบของ Fust OS
use std::fs;
use std::net::{Ipv4Addr, UdpSocket};
use std::process::{Command, ExitCode};

/// คืนค่า (RAM รวม, RAM ที่ใช้) หน่วย MiB
fn parse_meminfo(text: &str) -> Option<(u64, u64)> {
    let field = |name: &str| {
        text.lines()
            .find_map(|l| l.strip_prefix(name))
            .and_then(|v| v.split_whitespace().next())
            .and_then(|v| v.parse::<u64>().ok())
    };
    let total = field("MemTotal:")?;
    let available = field("MemAvailable:")?;
    Some((total / 1024, total.saturating_sub(available) / 1024))
}

/// หา default route ที่ metric ต่ำสุดจาก /proc/net/route
fn parse_default_route(text: &str) -> Option<(String, Ipv4Addr)> {
    text.lines()
        .skip(1)
        .filter_map(|line| {
            let f: Vec<&str> = line.split_whitespace().collect();
            if f.len() < 8 || f[1] != "00000000" || f[7] != "00000000" {
                return None;
            }
            let gateway = u32::from_str_radix(f[2], 16).ok()?;
            let metric: u32 = f[6].parse().ok()?;
            // ค่าในไฟล์เป็น little-endian บน x86_64
            Some((metric, f[0].to_string(), Ipv4Addr::from(gateway.to_le_bytes())))
        })
        .min_by_key(|r| r.0)
        .map(|r| (r.1, r.2))
}

fn parse_dns(text: &str) -> Vec<String> {
    text.lines()
        .filter_map(|l| {
            let mut words = l.split_whitespace();
            match words.next() {
                Some("nameserver") => words.next().map(str::to_string),
                _ => None,
            }
        })
        .collect()
}

fn format_uptime(text: &str) -> Option<String> {
    let secs = text.split_whitespace().next()?.parse::<f64>().ok()? as u64;
    let (days, hours, mins) = (secs / 86400, secs % 86400 / 3600, secs % 3600 / 60);
    Some(format!("{days}d {hours}h {mins}m"))
}

/// IP ต้นทางที่ใช้คุยกับ gateway (connect ของ UDP ไม่ส่งข้อมูลออกไป)
fn source_ip(gateway: Ipv4Addr) -> Option<String> {
    let socket = UdpSocket::bind("0.0.0.0:0").ok()?;
    socket.connect((gateway, 53)).ok()?;
    Some(socket.local_addr().ok()?.ip().to_string())
}

/// จำนวน service ที่ล้มเหลว หรือ None ถ้าถาม systemd ไม่ได้
fn failed_units() -> Option<usize> {
    let out = Command::new("systemctl")
        .args(["--failed", "--no-legend", "--plain"])
        .output()
        .ok()?;
    if !out.status.success() {
        return None;
    }
    let text = String::from_utf8_lossy(&out.stdout);
    Some(text.lines().filter(|l| !l.trim().is_empty()).count())
}

fn read(path: &str) -> String {
    fs::read_to_string(path).unwrap_or_default()
}

fn row(label: &str, value: Option<String>) {
    let value = value.unwrap_or_else(|| "unknown".to_string());
    println!("{label:<14}{value}");
}

fn status() {
    let text = |p: &str| Some(read(p).trim().to_string()).filter(|s| !s.is_empty());
    let route = parse_default_route(&read("/proc/net/route"));
    let dns = parse_dns(&read("/etc/resolv.conf"));

    row("Hostname:", text("/proc/sys/kernel/hostname"));
    row("Kernel:", text("/proc/sys/kernel/osrelease"));
    row("Uptime:", format_uptime(&read("/proc/uptime")));
    row(
        "CPUs:",
        std::thread::available_parallelism().ok().map(|n| n.to_string()),
    );
    row(
        "Memory:",
        parse_meminfo(&read("/proc/meminfo"))
            .map(|(total, used)| format!("{used} MiB used / {total} MiB total")),
    );
    row("IP address:", route.as_ref().and_then(|r| source_ip(r.1)));
    row(
        "Gateway:",
        route.as_ref().map(|r| format!("{} via {}", r.1, r.0)),
    );
    row("DNS:", Some(dns.join(", ")).filter(|s| !s.is_empty()));
    row("Failed units:", failed_units().map(|n| n.to_string()));
}

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    match args.iter().map(String::as_str).collect::<Vec<_>>().as_slice() {
        ["status"] => {
            status();
            ExitCode::SUCCESS
        }
        ["--version"] => {
            println!("fustctl {}", env!("CARGO_PKG_VERSION"));
            ExitCode::SUCCESS
        }
        _ => {
            eprintln!("Usage: fustctl <status|--version>");
            ExitCode::from(2)
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn meminfo() {
        let t = "MemTotal: 4009984 kB\nMemFree: 100 kB\nMemAvailable: 3763200 kB\n";
        assert_eq!(parse_meminfo(t), Some((3916, 241)));
        assert_eq!(parse_meminfo(""), None);
    }

    #[test]
    fn default_route() {
        let t = "Iface Destination Gateway Flags RefCnt Use Metric Mask MTU Window IRTT\n\
                 enp0s2 0002000A 00000000 0001 0 0 1024 00FFFFFF 0 0 0\n\
                 enp0s2 00000000 0202000A 0003 0 0 1024 00000000 0 0 0\n";
        assert_eq!(
            parse_default_route(t),
            Some(("enp0s2".to_string(), Ipv4Addr::new(10, 0, 2, 2)))
        );
        assert_eq!(parse_default_route("header only\n"), None);
    }

    #[test]
    fn dns() {
        let t = "# comment\nnameserver 10.0.2.3\nsearch .\n";
        assert_eq!(parse_dns(t), vec!["10.0.2.3"]);
    }

    #[test]
    fn uptime() {
        assert_eq!(format_uptime("90061.5 1.0"), Some("1d 1h 1m".to_string()));
    }
}
