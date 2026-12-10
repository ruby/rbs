//! LLM-owned.

/// Does `full` equal `ns[..p] ++ name[..n]`? (requires `p <= ns.len()`, `n <= name.len()`)
pub fn is_join(full: &[u32], ns: &[u32], p: usize, name: &[u32], n: usize) -> bool {
    if full.len() < p {
        return false;
    }
    if full.len() - p != n {
        return false;
    }
    let mut i = 0;
    while i < full.len() {
        let x = if i < p { ns[i] } else { name[i - p] };
        if full[i] != x {
            return false;
        }
        i += 1;
    }
    true
}

/// The index of `ns[..p] ++ name[..n]` in `all`, if it is there.
pub fn find_join(all: &[Vec<u32>], ns: &[u32], p: usize, name: &[u32], n: usize) -> Option<usize> {
    let mut j = 0;
    while j < all.len() {
        if is_join(&all[j], ns, p, name, n) {
            return Some(j);
        }
        j += 1;
    }
    None
}

/// The scope `ns[..p]` binds `name`: check every prefix of `name` under it.
pub fn finish(all: &[Vec<u32>], ns: &[u32], p: usize, name: &[u32]) -> Option<Vec<u32>> {
    let mut i = 0;
    while i < name.len() {
        match find_join(all, ns, p, name, i + 1) {
            Some(_) => {}
            None => return None,
        }
        i += 1;
    }
    match find_join(all, ns, p, name, name.len()) {
        Some(j) => Some(all[j].clone()),
        None => None,
    }
}

/// Is the name looked up through the enclosing scopes? (`found`: the name itself is declared)
pub fn is_lexical(absolute: bool, is_class: bool, len: usize, found: bool) -> bool {
    if absolute {
        len == 1 && !is_class && !found
    } else {
        true
    }
}

/// The name itself, when it is declared (at index `self_idx` of `all_names`).
pub fn self_lookup(all_names: &[Vec<u32>], self_idx: Option<usize>) -> Option<Vec<u32>> {
    match self_idx {
        Some(j) => Some(all_names[j].clone()),
        None => None,
    }
}

pub fn resolve(all_names: &[Vec<u32>], context: &[Vec<u32>], absolute: bool, is_class: bool, name: &[u32]) -> Option<Vec<u32>> {
    let self_idx = find_join(all_names, name, 0, name, name.len());
    let found = match self_idx {
        Some(_) => true,
        None => false,
    };
    if is_lexical(absolute, is_class, name.len(), found) {
        lexical_lookup(all_names, context, name)
    } else {
        self_lookup(all_names, self_idx)
    }
}

/// Scope by scope, innermost first, then the root: the first scope declaring `name[..1]`.
pub fn lexical_lookup(all_names: &[Vec<u32>], context: &[Vec<u32>], name: &[u32]) -> Option<Vec<u32>> {
    let mut k = 0;
    while k < context.len() {
        let ns: &[u32] = &context[k];
        match find_join(all_names, ns, ns.len(), name, 1) {
            Some(_) => return finish(all_names, ns, ns.len(), name),
            None => {}
        }
        k += 1;
    }
    match find_join(all_names, name, 0, name, 1) {
        Some(_) => finish(all_names, name, 0, name),
        None => None,
    }
}
