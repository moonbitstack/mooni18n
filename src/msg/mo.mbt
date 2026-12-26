///|
/// Zero-copy GNU gettext `.mo` binary message catalog backed directly by a
/// `BytesView`. Supports both little-endian (`0x950412de`) and big-endian
/// (`0xde120495`) magic headers, strict bounds checking on load, and O(log N)
/// binary search over sorted original strings. Implements `@spec.Catalog`.
struct MoCatalog {
  data : BytesView
  little_endian : Bool
  num_strings : Int32
  orig_off : Int32
  trans_off : Int32
  sorted : Bool
  nplurals : Int32
  plural_expr : PoPluralExpr?
}

///|
fn read_u32(data : BytesView, off : Int32, le : Bool) -> UInt32 {
  let b0 = data[off].to_uint()
  let b1 = data[off + 1].to_uint()
  let b2 = data[off + 2].to_uint()
  let b3 = data[off + 3].to_uint()
  if le {
    b0 | (b1 << 8) | (b2 << 16) | (b3 << 24)
  } else {
    (b0 << 24) | (b1 << 16) | (b2 << 8) | b3
  }
}

///|
fn check_u32_bound(u : UInt32, limit : Int32) -> Int32 raise @spec.Refused {
  if u > limit.reinterpret_as_uint() {
    raise @spec.Refused::ParseError("MO offset/length out of bounds")
  }
  u.reinterpret_as_int()
}

///|
fn compare_bytes(a : BytesView, b : BytesView) -> Int32 {
  let n = if a.length() < b.length() { a.length() } else { b.length() }
  for i = 0; i < n; i = i + 1 {
    let ba = a[i].to_int()
    let bb = b[i].to_int()
    if ba != bb {
      return ba.compare(bb)
    }
  }
  a.length().compare(b.length())
}

///|
/// Validate and wrap a GNU gettext `.mo` binary buffer without copying its
/// string payload. Raises `Refused::ParseError` on invalid magic, unsupported
/// revision, truncated tables, or out-of-bounds offsets.
pub fn MoCatalog::from_bytes(data : BytesView) -> MoCatalog raise @spec.Refused {
  let total = data.length()
  if total < 28 {
    raise @spec.Refused::ParseError("truncated MO header (< 28 bytes)")
  }
  let m0 = data[0].to_int()
  let m1 = data[1].to_int()
  let m2 = data[2].to_int()
  let m3 = data[3].to_int()
  let little_endian = if m0 == 0xde && m1 == 0x12 && m2 == 0x04 && m3 == 0x95 {
    true
  } else if m0 == 0x95 && m1 == 0x04 && m2 == 0x12 && m3 == 0xde {
    false
  } else {
    raise @spec.Refused::ParseError("invalid MO magic number")
  }
  let rev = read_u32(data, 4, little_endian)
  if rev >> 16 > 1U {
    raise @spec.Refused::ParseError("unsupported MO revision major")
  }
  let n_u32 = read_u32(data, 8, little_endian)
  let orig_u32 = read_u32(data, 12, little_endian)
  let trans_u32 = read_u32(data, 16, little_endian)
  if n_u32 > (total / 8).reinterpret_as_uint() {
    raise @spec.Refused::ParseError("MO string count exceeds file size")
  }
  let num_strings = n_u32.reinterpret_as_int()
  let orig_off = check_u32_bound(orig_u32, total)
  let trans_off = check_u32_bound(trans_u32, total)
  let table_bytes = num_strings * 8
  if orig_off > total - table_bytes || trans_off > total - table_bytes {
    raise @spec.Refused::ParseError("MO offset table extends past EOF")
  }
  let mut sorted = true
  let mut prev_orig : BytesView? = None
  for idx = 0; idx < num_strings; idx = idx + 1 {
    let o_pos = orig_off + idx * 8
    let o_len = check_u32_bound(read_u32(data, o_pos, little_endian), total)
    let o_start = check_u32_bound(
      read_u32(data, o_pos + 4, little_endian),
      total,
    )
    if o_len > total - o_start {
      raise @spec.Refused::ParseError("MO original string \{idx} out of bounds")
    }
    let t_pos = trans_off + idx * 8
    let t_len = check_u32_bound(read_u32(data, t_pos, little_endian), total)
    let t_start = check_u32_bound(
      read_u32(data, t_pos + 4, little_endian),
      total,
    )
    if t_len > total - t_start {
      raise @spec.Refused::ParseError(
        "MO translation string \{idx} out of bounds",
      )
    }
    let cur_orig = data[o_start:o_start + o_len]
    if prev_orig is Some(p) && compare_bytes(p, cur_orig) > 0 {
      sorted = false
    }
    prev_orig = Some(cur_orig)
  }
  let mut nplurals : Int32 = 2
  let mut plural_expr : PoPluralExpr? = None
  let base_cat : MoCatalog = {
    data,
    little_endian,
    num_strings,
    orig_off,
    trans_off,
    sorted,
    nplurals,
    plural_expr,
  }
  if base_cat.gettext("") is Some(hdr) {
    if extract_plural_forms_from_header(hdr) is Some((np, pe)) {
      nplurals = np
      plural_expr = Some(pe)
    }
  }
  {
    data,
    little_endian,
    num_strings,
    orig_off,
    trans_off,
    sorted,
    nplurals,
    plural_expr,
  }
}

///|
fn MoCatalog::orig_at(self : MoCatalog, idx : Int32) -> BytesView {
  let pos = self.orig_off + idx * 8
  let len = read_u32(self.data, pos, self.little_endian).reinterpret_as_int()
  let off = read_u32(self.data, pos + 4, self.little_endian).reinterpret_as_int()
  self.data[off:off + len]
}

///|
fn MoCatalog::trans_at(self : MoCatalog, idx : Int32) -> BytesView {
  let pos = self.trans_off + idx * 8
  let len = read_u32(self.data, pos, self.little_endian).reinterpret_as_int()
  let off = read_u32(self.data, pos + 4, self.little_endian).reinterpret_as_int()
  self.data[off:off + len]
}

///|
/// Number of message entries stored in this `.mo` catalog.
pub fn MoCatalog::len(self : MoCatalog) -> Int32 {
  self.num_strings
}

///|
/// Return `true` if the `.mo` file uses little-endian byte order.
pub fn MoCatalog::is_little_endian(self : MoCatalog) -> Bool {
  self.little_endian
}

///|
/// Return the declared `nplurals` count from the `.mo` header (default `2`).
pub fn MoCatalog::nplurals(self : MoCatalog) -> Int32 {
  self.nplurals
}

///|
/// Zero-copy raw byte lookup returning a `BytesView` slice into the backing
/// `.mo` buffer via O(log N) binary search when sorted.
pub fn MoCatalog::lookup_raw(self : MoCatalog, key : BytesView) -> BytesView? {
  if self.num_strings == 0 {
    return None
  }
  if self.sorted {
    let mut lo : Int32 = 0
    let mut hi : Int32 = self.num_strings - 1
    while lo <= hi {
      let mid = lo + (hi - lo) / 2
      let cmp = compare_bytes(self.orig_at(mid), key)
      if cmp == 0 {
        return Some(self.trans_at(mid))
      } else if cmp < 0 {
        lo = mid + 1
      } else {
        hi = mid - 1
      }
    }
    return None
  }
  for idx = 0; idx < self.num_strings; idx = idx + 1 {
    if compare_bytes(self.orig_at(idx), key) == 0 {
      return Some(self.trans_at(idx))
    }
  }
  None
}

///|
/// Look up a singular message by `msgid` in the `.mo` catalog.
pub fn MoCatalog::gettext(self : MoCatalog, msgid : String) -> String? {
  let key_bytes = @utf8.encode(msgid[:])
  self.lookup_raw(key_bytes[:]).map(fn(bs) { @utf8.decode_lossy(bs) })
}

///|
/// Look up a context-qualified message (`ctx + "\u{0004}" + msgid`).
pub fn MoCatalog::pgettext(
  self : MoCatalog,
  ctx : String,
  msgid : String,
) -> String? {
  self.gettext("\{ctx}\u{0004}\{msgid}")
}

///|
/// Look up a plural message (`msgid + "\u{0000}" + msgid_plural`) and select
/// the NUL-separated translation form via the catalog's `Plural-Forms` header.
pub fn MoCatalog::ngettext(
  self : MoCatalog,
  msgid : String,
  msgid_plural : String,
  n : Int64,
) -> String? {
  let key_bytes = @utf8.encode((msgid + "\u{0000}" + msgid_plural)[:])
  match self.lookup_raw(key_bytes[:]) {
    None => None
    Some(raw) => {
      let forms : Array[String] = []
      for f in @utf8.decode_lossy(raw).split("\u{0000}") {
        forms.push(f.to_owned())
      }
      if forms.is_empty() {
        return None
      }
      let idx = match self.plural_expr {
        Some(expr) => expr.eval(n)
        None => if n == 1L { 0 } else { 1 }
      }
      Some(if idx >= 0 && idx < forms.length() { forms[idx] } else { forms[0] })
    }
  }
}

///|
pub impl @spec.Catalog for MoCatalog with fn lookup(self, _locale, key) {
  self.gettext(key)
}

///|
pub impl @spec.Catalog for MoCatalog with fn lookup_plural(
  self,
  locale,
  key,
  cat,
) {
  let prefix = @utf8.encode((key + "\u{0000}")[:])
  for idx = 0; idx < self.num_strings; idx = idx + 1 {
    let orig = self.orig_at(idx)
    if orig.length() >= prefix.length() &&
      compare_bytes(orig[:prefix.length()], prefix[:]) == 0 {
      let forms : Array[String] = []
      for f in @utf8.decode_lossy(self.trans_at(idx)).split("\u{0000}") {
        forms.push(f.to_owned())
      }
      let cats = @plural.plural_categories(locale)
      for i = 0; i < cats.length(); i = i + 1 {
        if cats[i] == cat && i < forms.length() {
          return Some(forms[i])
        }
      }
    }
  }
  self.gettext(key)
}

///|
fn push_u32(buf : Array[Byte], v : UInt32, le : Bool) -> Unit {
  if le {
    buf.push((v & 0xffU).to_byte())
    buf.push(((v >> 8) & 0xffU).to_byte())
    buf.push(((v >> 16) & 0xffU).to_byte())
    buf.push(((v >> 24) & 0xffU).to_byte())
  } else {
    buf.push(((v >> 24) & 0xffU).to_byte())
    buf.push(((v >> 16) & 0xffU).to_byte())
    buf.push(((v >> 8) & 0xffU).to_byte())
    buf.push((v & 0xffU).to_byte())
  }
}

///|
/// Encode sorted `(msgid, msgstr)` entries into a valid GNU gettext `.mo`
/// binary buffer in either little-endian (`little_endian=true`) or big-endian
/// byte order.
pub fn encode_mo(
  entries : Array[(String, String)],
  little_endian~ : Bool = true,
) -> Bytes {
  let encoded = entries.map(fn(pair) {
    (@utf8.encode(pair.0[:]), @utf8.encode(pair.1[:]))
  })
  encoded.sort_by(fn(a, b) { compare_bytes(a.0[:], b.0[:]) })
  let n = encoded.length()
  let orig_off : UInt32 = 28U
  let trans_off : UInt32 = orig_off + (n * 8).reinterpret_as_uint()
  let mut cursor : UInt32 = trans_off + (n * 8).reinterpret_as_uint()
  let orig_meta : Array[(UInt32, UInt32)] = []
  let trans_meta : Array[(UInt32, UInt32)] = []
  for pair in encoded {
    let l = pair.0.length().reinterpret_as_uint()
    orig_meta.push((l, cursor))
    cursor = cursor + l + 1U
  }
  for pair in encoded {
    let l = pair.1.length().reinterpret_as_uint()
    trans_meta.push((l, cursor))
    cursor = cursor + l + 1U
  }
  let out : Array[Byte] = []
  push_u32(out, 0x950412deU, little_endian)
  push_u32(out, 0U, little_endian)
  push_u32(out, n.reinterpret_as_uint(), little_endian)
  push_u32(out, orig_off, little_endian)
  push_u32(out, trans_off, little_endian)
  push_u32(out, 0U, little_endian)
  push_u32(out, 0U, little_endian)
  for m in orig_meta {
    push_u32(out, m.0, little_endian)
    push_u32(out, m.1, little_endian)
  }
  for m in trans_meta {
    push_u32(out, m.0, little_endian)
    push_u32(out, m.1, little_endian)
  }
  for pair in encoded {
    for b in pair.0 {
      out.push(b)
    }
    out.push(b'\x00')
  }
  for pair in encoded {
    for b in pair.1 {
      out.push(b)
    }
    out.push(b'\x00')
  }
  Bytes::from_array(out)
}
