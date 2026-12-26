///|
priv enum PoExpr {
  Num(Int64)
  VarN
  Not(PoExpr)
  Neg(PoExpr)
  Bin(String, PoExpr, PoExpr)
  Ternary(PoExpr, PoExpr, PoExpr)
}

///|
/// Parsed, safe AST for a GNU gettext `Plural-Forms: plural=EXPR;` C arithmetic
/// expression evaluated without dynamic code execution.
struct PoPluralExpr {
  root : PoExpr
}

///|
priv struct PoLex {
  chars : Array[Char]
  mut pos : Int32
}

///|
fn PoLex::skip(self : PoLex) -> Unit {
  while self.pos < self.chars.length() {
    let c = self.chars[self.pos]
    if c == ' ' || c == '\t' || c == '\n' || c == '\r' {
      self.pos = self.pos + 1
    } else {
      break
    }
  }
}

///|
fn PoLex::match_str(self : PoLex, tok : String) -> Bool {
  self.skip()
  let t = tok.to_array()
  if self.pos + t.length() > self.chars.length() {
    return false
  }
  for i = 0; i < t.length(); i = i + 1 {
    if self.chars[self.pos + i] != t[i] {
      return false
    }
  }
  self.pos = self.pos + t.length()
  true
}

///|
fn PoLex::parse_ternary(self : PoLex) -> PoExpr raise @spec.Refused {
  let cond = self.parse_or()
  if self.match_str("?") {
    let t_br = self.parse_ternary()
    if !self.match_str(":") {
      raise @spec.Refused::ParseError("expected ':' in Plural-Forms ternary")
    }
    Ternary(cond, t_br, self.parse_ternary())
  } else {
    cond
  }
}

///|
fn PoLex::parse_or(self : PoLex) -> PoExpr raise @spec.Refused {
  let mut lhs = self.parse_and()
  while self.match_str("||") {
    lhs = Bin("||", lhs, self.parse_and())
  }
  lhs
}

///|
fn PoLex::parse_and(self : PoLex) -> PoExpr raise @spec.Refused {
  let mut lhs = self.parse_eq()
  while self.match_str("&&") {
    lhs = Bin("&&", lhs, self.parse_eq())
  }
  lhs
}

///|
fn PoLex::parse_eq(self : PoLex) -> PoExpr raise @spec.Refused {
  let mut lhs = self.parse_rel()
  while true {
    if self.match_str("==") {
      lhs = Bin("==", lhs, self.parse_rel())
    } else if self.match_str("!=") {
      lhs = Bin("!=", lhs, self.parse_rel())
    } else {
      break
    }
  }
  lhs
}

///|
fn PoLex::parse_rel(self : PoLex) -> PoExpr raise @spec.Refused {
  let mut lhs = self.parse_add()
  while true {
    if self.match_str("<=") {
      lhs = Bin("<=", lhs, self.parse_add())
    } else if self.match_str(">=") {
      lhs = Bin(">=", lhs, self.parse_add())
    } else if self.match_str("<") {
      lhs = Bin("<", lhs, self.parse_add())
    } else if self.match_str(">") {
      lhs = Bin(">", lhs, self.parse_add())
    } else {
      break
    }
  }
  lhs
}

///|
fn PoLex::parse_add(self : PoLex) -> PoExpr raise @spec.Refused {
  let mut lhs = self.parse_mul()
  while true {
    if self.match_str("+") {
      lhs = Bin("+", lhs, self.parse_mul())
    } else if self.match_str("-") {
      lhs = Bin("-", lhs, self.parse_mul())
    } else {
      break
    }
  }
  lhs
}

///|
fn PoLex::parse_mul(self : PoLex) -> PoExpr raise @spec.Refused {
  let mut lhs = self.parse_unary()
  while true {
    if self.match_str("*") {
      lhs = Bin("*", lhs, self.parse_unary())
    } else if self.match_str("/") {
      lhs = Bin("/", lhs, self.parse_unary())
    } else if self.match_str("%") {
      lhs = Bin("%", lhs, self.parse_unary())
    } else {
      break
    }
  }
  lhs
}

///|
fn PoLex::parse_unary(self : PoLex) -> PoExpr raise @spec.Refused {
  if self.match_str("!") {
    return Not(self.parse_unary())
  }
  if self.match_str("-") {
    return Neg(self.parse_unary())
  }
  if self.match_str("+") {
    return self.parse_unary()
  }
  if self.match_str("(") {
    let e = self.parse_ternary()
    if !self.match_str(")") {
      raise @spec.Refused::ParseError("unclosed '(' in Plural-Forms expression")
    }
    return e
  }
  self.skip()
  if self.pos < self.chars.length() {
    let c = self.chars[self.pos]
    if c == 'n' {
      self.pos = self.pos + 1
      return VarN
    }
    if c >= '0' && c <= '9' {
      let mut acc : Int64 = 0L
      while self.pos < self.chars.length() &&
            self.chars[self.pos] >= '0' &&
            self.chars[self.pos] <= '9' {
        acc = acc * 10L +
          (self.chars[self.pos].to_int() - '0'.to_int()).to_int64()
        self.pos = self.pos + 1
      }
      return Num(acc)
    }
  }
  raise @spec.Refused::ParseError(
    "unexpected token in Plural-Forms at \{self.pos}",
  )
}

///|
/// Parse a GNU gettext `Plural-Forms` C expression (e.g.
/// `"n%10==1 && n%100!=11 ? 0 : n%10>=2 && n%10<=4 && (n%100<12 || n%100>14) ? 1 : 2"`).
pub fn PoPluralExpr::parse(
  expr : StringView,
) -> PoPluralExpr raise @spec.Refused {
  let clean = expr.trim().to_owned()
  let trimmed = if clean.has_suffix(";") {
    clean[:clean.length() - 1].trim().to_owned()
  } else {
    clean
  }
  let lex : PoLex = { chars: trimmed.to_array(), pos: 0, }
  let root = lex.parse_ternary()
  lex.skip()
  if lex.pos < lex.chars.length() {
    raise @spec.Refused::ParseError(
      "trailing tokens in Plural-Forms expression at \{lex.pos}",
    )
  }
  { root, }
}

///|
fn eval_po_expr(expr : PoExpr, n : Int64) -> Int64 {
  match expr {
    Num(k) => k
    VarN => n
    Not(e) => if eval_po_expr(e, n) == 0L { 1L } else { 0L }
    Neg(e) => -eval_po_expr(e, n)
    Ternary(c, t, f) =>
      if eval_po_expr(c, n) != 0L {
        eval_po_expr(t, n)
      } else {
        eval_po_expr(f, n)
      }
    Bin(op, a, b) =>
      match op {
        "||" =>
          if eval_po_expr(a, n) != 0L || eval_po_expr(b, n) != 0L {
            1L
          } else {
            0L
          }
        "&&" =>
          if eval_po_expr(a, n) != 0L && eval_po_expr(b, n) != 0L {
            1L
          } else {
            0L
          }
        "==" => if eval_po_expr(a, n) == eval_po_expr(b, n) { 1L } else { 0L }
        "!=" => if eval_po_expr(a, n) != eval_po_expr(b, n) { 1L } else { 0L }
        "<" => if eval_po_expr(a, n) < eval_po_expr(b, n) { 1L } else { 0L }
        "<=" => if eval_po_expr(a, n) <= eval_po_expr(b, n) { 1L } else { 0L }
        ">" => if eval_po_expr(a, n) > eval_po_expr(b, n) { 1L } else { 0L }
        ">=" => if eval_po_expr(a, n) >= eval_po_expr(b, n) { 1L } else { 0L }
        "+" => eval_po_expr(a, n) + eval_po_expr(b, n)
        "-" => eval_po_expr(a, n) - eval_po_expr(b, n)
        "*" => eval_po_expr(a, n) * eval_po_expr(b, n)
        "/" => {
          let r = eval_po_expr(b, n)
          if r == 0L {
            0L
          } else {
            eval_po_expr(a, n) / r
          }
        }
        "%" => {
          let r = eval_po_expr(b, n)
          if r == 0L {
            0L
          } else {
            eval_po_expr(a, n) % r
          }
        }
        _ => 0L
      }
  }
}

///|
/// Evaluate this `Plural-Forms` expression for count `n` and return the
/// non-negative plural slot index `msgstr[i]`.
pub fn PoPluralExpr::eval(self : PoPluralExpr, n : Int64) -> Int32 {
  let abs_n = if n < 0L { -n } else { n }
  let res = eval_po_expr(self.root, abs_n)
  if res < 0L {
    0
  } else {
    res.to_int()
  }
}

///|
/// Parse a full `Plural-Forms:` header line (e.g. `"nplurals=3; plural=(...);"`)
/// returning `(nplurals, PoPluralExpr)`.
pub fn parse_plural_forms_header(
  header : StringView,
) -> (Int32, PoPluralExpr) raise @spec.Refused {
  let mut nplurals : Int32 = 2
  let mut expr_str : String? = None
  for seg_v in header.to_owned().split(";") {
    let seg = seg_v.trim().to_owned()
    if seg.has_prefix("nplurals=") {
      match parse_int_ascii(seg[9:].to_owned()) {
        Some(n) if n > 0 => nplurals = n
        _ => raise @spec.Refused::ParseError("invalid nplurals in \{seg}")
      }
    } else if seg.has_prefix("plural=") {
      expr_str = Some(seg[7:].trim().to_owned())
    }
  }
  match expr_str {
    Some(es) => (nplurals, PoPluralExpr::parse(es[:]))
    None =>
      raise @spec.Refused::ParseError("missing plural= in Plural-Forms header")
  }
}

///|
fn extract_plural_forms_from_header(header : String) -> (Int32, PoPluralExpr)? {
  for line_v in header.split("\n") {
    let line = line_v.trim().to_owned()
    if line.has_prefix("Plural-Forms:") {
      return Some(parse_plural_forms_header(line[13:].trim())) catch {
        _ => None
      }
    }
  }
  None
}
