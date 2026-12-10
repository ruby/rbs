//! A line-oriented front end to the verified `resolve`. Plain Rust: nothing here is
//! translated or verified. Its one duty is the precondition of `resolve`, which
//! `query` checks before the call. (`djinn!` emits no `resolve_checked` companion
//! for this function: membership in a list of lists is not among the preconditions
//! it can turn into a run-time check.)
//!
//! Input, one command per line, symbols as integers:
//!
//! ```text
//! E                         start a new environment
//! N 1 2                     declare the type name ::1::2
//! Q R C 5 6 / 1 2 / 1       resolve the relative class name 5::6 in context [::1::2, ::1] (innermost first)
//! Q A O 5 6                 resolve the absolute name ::5::6, not a class name (O: other), in the empty context
//! ```
//!
//! Output, one line per `Q`: the components of the resolved name, `-` for no
//! resolution, or `! message` when the query breaks the precondition.

use crate::spec::resolve;
use std::io::{BufRead, Write};

/// `resolve`, for arguments that may break its precondition.
pub fn query(all_names: &[Vec<u32>], context: &[Vec<u32>], absolute: bool, is_class: bool, name: &[u32]) -> Result<Option<Vec<u32>>, String> {
    if name.is_empty() {
        return Err("the name is empty".into());
    }
    if let Some(c) = context.iter().find(|c| !all_names.contains(c)) {
        // RBS raises "Context must be normalized" here.
        return Err(format!("context must be normalized: {c:?} is not declared"));
    }
    Ok(resolve(all_names, context, absolute, is_class, name))
}

fn path(tokens: &[&str]) -> Result<Vec<u32>, String> {
    tokens.iter().map(|t| t.parse::<u32>().map_err(|_| format!("not a symbol id: `{t}`"))).collect()
}

pub fn run(input: impl BufRead, mut out: impl Write) -> std::io::Result<()> {
    let mut all_names: Vec<Vec<u32>> = Vec::new();
    for line in input.lines() {
        let line = line?;
        let tokens: Vec<&str> = line.split_whitespace().collect();
        match tokens.split_first() {
            None => {}
            Some((&"E", _)) => all_names.clear(),
            Some((&"N", rest)) => match path(rest) {
                Ok(p) => all_names.push(p),
                Err(e) => writeln!(out, "! {e}")?,
            },
            Some((&"Q", rest)) => {
                let answer = (|| -> Result<Option<Vec<u32>>, String> {
                    let (kind, rest) = rest.split_first().ok_or("missing A or R")?;
                    let absolute = match *kind {
                        "A" => true,
                        "R" => false,
                        other => return Err(format!("expected A or R, got `{other}`")),
                    };
                    let (kind, rest) = rest.split_first().ok_or("missing C or O")?;
                    let is_class = match *kind {
                        "C" => true,
                        "O" => false,
                        other => return Err(format!("expected C or O, got `{other}`")),
                    };
                    let mut parts = rest.split(|t| *t == "/");
                    let name = path(parts.next().unwrap_or(&[]))?;
                    let context = parts.map(path).collect::<Result<Vec<_>, _>>()?;
                    query(&all_names, &context, absolute, is_class, &name)
                })();
                match answer {
                    Ok(Some(full)) => writeln!(out, "{}", full.iter().map(u32::to_string).collect::<Vec<_>>().join(" "))?,
                    Ok(None) => writeln!(out, "-")?,
                    Err(e) => writeln!(out, "! {e}")?,
                }
            }
            Some((other, _)) => writeln!(out, "! unknown command `{other}`")?,
        }
    }
    Ok(())
}
