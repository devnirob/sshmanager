// Shared path and target validation at the platform boundary.
use std::{slice, str};

fn allowed(value: &str, kind: i32) -> bool {
    if value.is_empty() || value.chars().any(char::is_control) {
        return false;
    }
    match kind {
        0 => value.parse::<std::net::IpAddr>().is_ok()
            || (value.len() <= 253 && value.split('.').all(|s|
                !s.is_empty() && s.len() <= 63 && !s.starts_with('-') && !s.ends_with('-')
                && s.chars().all(|c| c.is_ascii_alphanumeric() || c == '-' || c == '_'))),
        1 => value != "." && value != ".." && !value.contains(['/', '\\']),
        2 => {
            let stem = value.split('.').next().unwrap_or_default().trim_end().to_ascii_uppercase();
            allowed(value, 1) && !value.contains([':', '*', '?', '"', '<', '>', '|'])
                && !value.ends_with([' ', '.'])
                && !matches!(stem.as_str(), "CON" | "NUL" | "PRN" | "AUX" | "CONIN$" | "CONOUT$")
                && !["COM", "LPT"].iter().any(|prefix| stem.strip_prefix(prefix)
                    .is_some_and(|n| n.chars().count() == 1 && n.chars().all(char::is_numeric)))
        }
        _ => false,
    }
}

/// Safety: the caller supplies a readable byte buffer for the duration of this call.
#[no_mangle]
pub unsafe extern "C" fn ssh_allowed(ptr: *const u8, len: usize, kind: i32) -> i32 {
    if ptr.is_null() || len > 65535 { return 0; }
    str::from_utf8(slice::from_raw_parts(ptr, len)).is_ok_and(|s| allowed(s, kind)) as i32
}

#[test]
fn host_and_paths() {
    for host in ["::1", "server-1.example.org", "192.0.2.1"] { assert!(allowed(host, 0)); }
    for bad in ["user@machine", "-o", "x\n", "a b", "x/y"] { assert!(!allowed(bad, 0)); }
    for bad in ["..", "a/b", "..\\foo", "x\0"] { assert!(!allowed(bad, 1)); }
    for bad in ["AUX.txt", "Lpt1", "name:stream", "x."] { assert!(!allowed(bad, 2)); }
    assert!(allowed("বাংলা.txt", 2));
}
