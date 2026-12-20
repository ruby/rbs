use crate::ids::{SymbolId, TypeName};
use crate::interners::Interners;

#[derive(Copy, Clone, Debug, PartialEq, Eq, Hash)]
pub struct Dependency {
    pub(super) parent: TypeName,
    pub(super) segment: SymbolId,
}

impl Dependency {
    pub(super) fn from_name(interners: &Interners, name: TypeName) -> Self {
        let names = &interners.type_names;
        Self {
            parent: names.parent(name).expect("type name must not be a root"),
            segment: names
                .last_segment(name)
                .expect("type name must not be a root"),
        }
    }

    #[must_use]
    pub fn type_name(&self, interners: &Interners) -> TypeName {
        interners.type_names.child_id(self.parent, self.segment)
    }

    #[must_use]
    pub fn display(&self, interners: &Interners) -> String {
        let names = &interners.type_names;
        let mut name = names.display(self.parent, &interners.strings);
        if !names.is_root(self.parent) {
            name.push_str("::");
        }
        name.push_str(interners.strings.resolve(self.segment));
        name
    }
}
