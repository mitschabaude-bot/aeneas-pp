module
public import Aeneas.Std.String
public import Aeneas.Std.Core.Iter
public import Aeneas.Std.SliceIter
public section

namespace Aeneas.Std

@[rust_type "core::str::iter::Chars" (body := .opaque)]
structure core.str.iter.Chars where
  iter : core.slice.iter.Iter U8

/-- The first character of the remaining bytes, which advance past its UTF-8 encoding; `none` at the end. Bytes
that are not UTF-8 panic: a `str` always is. -/
@[expose, rust_fun "core::str::iter::{core::iter::traits::iterator::Iterator<core::str::iter::Chars<'a>, char>}::next"]
def core.str.iter.IteratorChars.next (self : core.str.iter.Chars) : Result ((Option Char) × core.str.iter.Chars) :=
  if self.iter.i < self.iter.slice.val.length then
    match String.fromUTF8? ⟨((self.iter.slice.val.drop self.iter.i).map (fun b => UInt8.ofNat b.val)).toArray⟩ with
    | none => .fail .panic
    | some text =>
      match text.toList.head? with
      | none => .fail .panic
      | some c => .ok (some c, ⟨{ self.iter with i := self.iter.i + c.utf8Size }⟩)
  else .ok (none, self)

-- TODO:
@[rust_fun "core::str::iter::{core::iter::traits::iterator::Iterator<core::str::iter::Chars<'a>, char>}::collect"]
opaque core.str.iter.IteratorChars.collect
  {B : Type _} (itertraitscollectFromIteratorBCharInst :
  core.iter.traits.collect.FromIterator B Char) :
  core.str.iter.Chars → Result B

@[expose, reducible, rust_trait_impl
  "core::iter::traits::iterator::Iterator<core::str::iter::Chars<'a>, char>"]
def core.iter.traits.iterator.IteratorChars :
  core.iter.traits.iterator.Iterator core.str.iter.Chars Char := {
  next := core.str.iter.IteratorChars.next
}

@[expose, rust_fun "core::str::{str}::chars"]
def core.str.Str.chars (s : Str) : Result core.str.iter.Chars :=
  .ok { iter := { slice := s, i := 0 } }

end Aeneas.Std
