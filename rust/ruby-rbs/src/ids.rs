//! Content-addressed, type-tagged 64-bit IDs.
//!
//! Different ID domains (interned strings, type names, ...) share the same
//! underlying `NonZeroU64` representation but are distinguished at the
//! type level via a phantom tag, so a `SymbolId` cannot be silently used
//! where a `TypeName` is expected.
//!
//! The value of an ID is the 64-bit xxh3 hash of its content (with `0`
//! folded to `1` to keep the niche optimization on `Option<Id<T>>`).
//! Because IDs are derived from content, two independently-built
//! interners that see the same value assign the same ID — merging is
//! just a `HashMap` union, no remap walk needed.
//!
//! ```
//! use ruby_rbs::ids::{Id, SymbolId};
//! enum OtherTag {}
//! type OtherId = Id<OtherTag>;
//!
//! fn takes_symbol(_: SymbolId) {}
//! // takes_symbol(OtherId::from_hash(0)); // compile error
//! ```

use std::cmp::Ordering;
use std::hash::{BuildHasherDefault, Hash, Hasher};
use std::marker::PhantomData;
use std::num::NonZeroU64;

/// A 64-bit content-addressed ID tagged with a domain marker `T`.
///
/// The tag is a zero-sized type parameter — typically an uninhabited enum —
/// used only to distinguish ID domains at the type level.
pub struct Id<T> {
    raw: NonZeroU64,
    _tag: PhantomData<fn() -> T>,
}

impl<T> Id<T> {
    /// Wrap a 64-bit hash as an `Id`. A hash of `0` is folded to `1`
    /// so the representation stays non-zero (enabling niche optimization
    /// in `Option<Id<T>>`). Collisions on the folded value are vanishingly
    /// rare in 2^64 space.
    #[must_use]
    pub fn from_hash(h: u64) -> Self {
        let raw = NonZeroU64::new(h).unwrap_or(NonZeroU64::new(1).unwrap());
        Self {
            raw,
            _tag: PhantomData,
        }
    }

    /// Wrap a pre-validated non-zero value.
    #[must_use]
    pub fn from_raw(raw: NonZeroU64) -> Self {
        Self {
            raw,
            _tag: PhantomData,
        }
    }

    /// The underlying non-zero 64-bit value.
    #[must_use]
    pub fn raw(self) -> NonZeroU64 {
        self.raw
    }

    /// The underlying 64-bit value as a plain integer.
    #[must_use]
    pub fn get(self) -> u64 {
        self.raw.get()
    }
}

// Manual trait impls — `#[derive(...)]` on a struct with `PhantomData<T>`
// would add unnecessary bounds on `T`, but `Id<T>` is always copyable,
// hashable, etc. regardless of the tag.

impl<T> Copy for Id<T> {}

impl<T> Clone for Id<T> {
    fn clone(&self) -> Self {
        *self
    }
}

impl<T> PartialEq for Id<T> {
    fn eq(&self, other: &Self) -> bool {
        self.raw == other.raw
    }
}

impl<T> Eq for Id<T> {}

impl<T> PartialOrd for Id<T> {
    fn partial_cmp(&self, other: &Self) -> Option<Ordering> {
        Some(self.cmp(other))
    }
}

impl<T> Ord for Id<T> {
    fn cmp(&self, other: &Self) -> Ordering {
        self.raw.cmp(&other.raw)
    }
}

impl<T> Hash for Id<T> {
    fn hash<H: Hasher>(&self, state: &mut H) {
        self.raw.hash(state);
    }
}

impl<T> std::fmt::Debug for Id<T> {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        let tag = std::any::type_name::<T>()
            .rsplit("::")
            .next()
            .unwrap_or("Id");
        write!(f, "{}({:#018x})", tag, self.raw.get())
    }
}

/// Tag for IDs produced by the string interner.
pub enum SymbolTag {}

/// Identifier for an interned string. Content-addressed: `xxh3_64` of the
/// string bytes.
pub type SymbolId = Id<SymbolTag>;

/// Tag for IDs produced by the type-name interner.
pub enum TypeNameTag {}

/// Identifier for an interned type name. Content-addressed: derived from
/// the parent type name's hash and the last segment's hash.
pub type TypeName = Id<TypeNameTag>;

/// `Id<T>` is already an xxh3 hash, so this passes it through instead of
/// re-hashing with `SipHash`.
#[derive(Default)]
pub(crate) struct IdHasher(u64);

impl Hasher for IdHasher {
    fn finish(&self) -> u64 {
        self.0
    }

    fn write_u64(&mut self, n: u64) {
        self.0 = n;
    }

    fn write(&mut self, _bytes: &[u8]) {
        unreachable!("IdHasher only hashes Id<T> values")
    }
}

// IdHasher cannot hash a slice of ids: it keeps only the last u64 written and
// panics on the usize length prefix.
#[derive(Default)]
pub(crate) struct IdSliceHasher(u64);

impl Hasher for IdSliceHasher {
    fn finish(&self) -> u64 {
        self.0
    }

    fn write_u64(&mut self, n: u64) {
        self.0 = (self.0.rotate_left(5) ^ n).wrapping_mul(0x517c_c1b7_2722_0a95);
    }

    fn write_usize(&mut self, n: usize) {
        self.write_u64(n as u64);
    }

    fn write(&mut self, _bytes: &[u8]) {
        unreachable!("IdSliceHasher only hashes Id<T> slices")
    }
}

/// `HashMap` keyed by `Id<T>` that skips re-hashing; see [`IdHasher`].
pub(crate) type IdHashMap<T, V> = std::collections::HashMap<Id<T>, V, BuildHasherDefault<IdHasher>>;

pub(crate) type IdHashSet<T> = std::collections::HashSet<Id<T>, BuildHasherDefault<IdHasher>>;

/// Insertion-ordered like Ruby's `Hash`; `Environment` consumers depend on
/// that order for deterministic results.
///
/// Keyed by `Id<T>` (named by its tag, e.g. `IdIndexMap<TypeNameTag, _>`) so
/// that `IdHasher` only ever sees the single `write_u64` of an `Id<T>`.
pub(crate) type IdIndexMap<T, V> = indexmap::IndexMap<Id<T>, V, BuildHasherDefault<IdHasher>>;

#[cfg(test)]
mod tests {
    use super::*;

    enum FooTag {}
    enum BarTag {}
    type FooId = Id<FooTag>;
    type BarId = Id<BarTag>;

    #[test]
    fn from_hash_preserves_nonzero_value() {
        let id = FooId::from_hash(42);
        assert_eq!(id.get(), 42);
    }

    #[test]
    fn from_hash_folds_zero_to_one() {
        let id = FooId::from_hash(0);
        assert_eq!(id.get(), 1);
    }

    #[test]
    fn option_is_niche_optimized() {
        assert_eq!(
            std::mem::size_of::<Option<FooId>>(),
            std::mem::size_of::<FooId>(),
        );
        assert_eq!(std::mem::size_of::<FooId>(), 8);
    }

    #[test]
    fn equality_and_ordering() {
        let a = FooId::from_hash(10);
        let b = FooId::from_hash(10);
        let c = FooId::from_hash(20);
        assert_eq!(a, b);
        assert_ne!(a, c);
        assert!(a < c);
    }

    #[test]
    fn different_tags_are_distinct_types() {
        let _foo = FooId::from_hash(1);
        let _bar = BarId::from_hash(1);
        // The following would not compile:
        //     let _: FooId = _bar;
    }

    #[test]
    fn debug_shows_tag_name_and_hex() {
        let foo = FooId::from_hash(0xDEAD_BEEF);
        assert_eq!(format!("{foo:?}"), "FooTag(0x00000000deadbeef)");
    }
}
