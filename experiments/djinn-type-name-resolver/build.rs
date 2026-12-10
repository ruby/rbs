// Written by `cargo djinn translate`: rebuild (and so rerun the djinn build
// gate) when a file is added under the solution or the proofs.
fn main() {
    let mut feats: Vec<String> = std::env::vars()
        .filter_map(|(k, v)| {
            let s = k.strip_prefix("CARGO_FEATURE_")?;
            if v.is_empty() || v == "0" || s == "DEFAULT" { return None; }
            Some(s.to_ascii_lowercase())
        })
        .collect();
    feats.sort();
    println!("cargo:rustc-env=DJINN_ACTIVE_FEATURES={}", feats.join(","));
    println!("cargo:rerun-if-changed=djinn/solution");
    println!("cargo:rerun-if-changed=djinn/proofs/RbsResolver");
    println!("cargo:rerun-if-env-changed=DJINN_BACKEND");
}
