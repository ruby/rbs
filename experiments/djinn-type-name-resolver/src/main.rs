//! `rbs-djinn-resolver < queries`: see `driver.rs` for the format.
fn main() -> std::io::Result<()> {
    let stdin = std::io::stdin().lock();
    let stdout = std::io::BufWriter::new(std::io::stdout().lock());
    rbs_djinn_resolver::driver::run(stdin, stdout)
}
