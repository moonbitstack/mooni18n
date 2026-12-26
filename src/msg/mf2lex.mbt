///|
priv enum Mf2Operand {
  Lit(String)
  Var(String)
}

///|
priv struct Mf2Expr {
  operand : Mf2Operand?
  func : String?
  options : Array[(String, Mf2Operand)]
}

///|
priv enum Mf2Part {
  Text(String)
  Expr(Mf2Expr)
  MarkupOpen(String, Array[(String, Mf2Operand)])
  MarkupClose(String)
  MarkupStandalone(String, Array[(String, Mf2Operand)])
}

///|
priv enum Mf2Decl {
  Input(String, Mf2Expr)
  Local(String, Mf2Expr)
}

///|
priv enum Mf2Key {
  Wildcard
  Lit(String)
}

///|
priv struct Mf2Variant {
  keys : Array[Mf2Key]
  pattern : Array[Mf2Part]
}

///|
priv enum Mf2Body {
  Pattern(Array[Mf2Part])
  Match(Array[String], Array[Mf2Variant])
}

///|
priv struct Mf2Cur {
  chars : Array[Char]
  mut pos : Int32
}

///|
fn Mf2Cur::eof(self : Mf2Cur) -> Bool {
  self.pos >= self.chars.length()
}

///|
fn Mf2Cur::peek(self : Mf2Cur) -> Char {
  self.chars[self.pos]
}

///|
fn Mf2Cur::skip_ws(self : Mf2Cur) -> Unit {
  while !self.eof() {
    let c = self.peek()
    if c == ' ' || c == '\t' || c == '\n' || c == '\r' {
      self.pos = self.pos + 1
    } else {
      break
    }
  }
}

///|
fn is_mf2_name_char(c : Char) -> Bool {
  (c >= 'a' && c <= 'z') ||
  (c >= 'A' && c <= 'Z') ||
  (c >= '0' && c <= '9') ||
  c == '_' ||
  c == '-' ||
  c == '.' ||
  c == ':'
}

///|
fn Mf2Cur::read_name(self : Mf2Cur) -> String raise @spec.Refused {
  let start = self.pos
  while !self.eof() && is_mf2_name_char(self.peek()) {
    self.pos = self.pos + 1
  }
  if self.pos == start {
    raise @spec.Refused::ParseError("expected MF2 identifier at \{self.pos}")
  }
  String::from_array(self.chars[start:self.pos])
}

///|
fn Mf2Cur::read_quoted(self : Mf2Cur) -> String raise @spec.Refused {
  if self.eof() || self.peek() != '|' {
    raise @spec.Refused::ParseError("expected '|' in MF2 quoted literal")
  }
  self.pos = self.pos + 1
  let sb = StringBuilder()
  while !self.eof() {
    let c = self.peek()
    if c == '\\' {
      self.pos = self.pos + 1
      if self.eof() {
        raise @spec.Refused::ParseError("dangling escape in MF2 quoted literal")
      }
      let esc = self.peek()
      if esc == '\\' || esc == '|' || esc == '{' || esc == '}' {
        sb.write_char(esc)
        self.pos = self.pos + 1
      } else {
        raise @spec.Refused::ParseError("invalid MF2 escape \\\{esc}")
      }
    } else if c == '|' {
      self.pos = self.pos + 1
      return sb.to_string()
    } else {
      sb.write_char(c)
      self.pos = self.pos + 1
    }
  }
  raise @spec.Refused::ParseError("unclosed MF2 '|' literal")
}

///|
fn Mf2Cur::read_operand(self : Mf2Cur) -> Mf2Operand raise @spec.Refused {
  self.skip_ws()
  if self.eof() {
    raise @spec.Refused::ParseError("unexpected EOF reading MF2 operand")
  }
  if self.peek() == '$' {
    self.pos = self.pos + 1
    Var(self.read_name())
  } else if self.peek() == '|' {
    Lit(self.read_quoted())
  } else {
    Lit(self.read_name())
  }
}

///|
fn Mf2Cur::read_options(
  self : Mf2Cur,
) -> Array[(String, Mf2Operand)] raise @spec.Refused {
  let opts : Array[(String, Mf2Operand)] = []
  let seen : Map[String, Bool] = Map([])
  while true {
    self.skip_ws()
    if self.eof() ||
      self.peek() == '}' ||
      self.peek() == '/' ||
      self.peek() == '@' {
      break
    }
    let key = self.read_name()
    self.skip_ws()
    if self.eof() || self.peek() != '=' {
      raise @spec.Refused::ParseError("expected '=' after MF2 option \{key}")
    }
    self.pos = self.pos + 1
    let rhs = self.read_operand()
    if seen.contains(key) {
      raise @spec.Refused::ParseError("duplicate MF2 option: \{key}")
    }
    seen[key] = true
    opts.push((key, rhs))
  }
  while !self.eof() {
    self.skip_ws()
    if self.eof() || self.peek() != '@' {
      break
    }
    self.pos = self.pos + 1
    let _ = self.read_name()
    self.skip_ws()
    if !self.eof() && self.peek() == '=' {
      self.pos = self.pos + 1
      let _ = self.read_operand()
    }
  }
  opts
}

///|
fn Mf2Cur::read_expr_body(self : Mf2Cur) -> Mf2Expr raise @spec.Refused {
  self.skip_ws()
  let operand : Mf2Operand? = if !self.eof() &&
    self.peek() != ':' &&
    self.peek() != '}' {
    Some(self.read_operand())
  } else {
    None
  }
  self.skip_ws()
  let mut func : String? = None
  let mut options : Array[(String, Mf2Operand)] = []
  if !self.eof() && self.peek() == ':' {
    self.pos = self.pos + 1
    func = Some(self.read_name())
    options = self.read_options()
  }
  self.skip_ws()
  if operand is None && func is None {
    raise @spec.Refused::ParseError("empty MF2 expression '{}'")
  }
  { operand, func, options, }
}

///|
fn Mf2Cur::read_placeholder(self : Mf2Cur) -> Mf2Part raise @spec.Refused {
  if self.eof() || self.peek() != '{' {
    raise @spec.Refused::ParseError("expected '{' in MF2 placeholder")
  }
  self.pos = self.pos + 1
  self.skip_ws()
  if self.eof() {
    raise @spec.Refused::ParseError("unclosed MF2 '{'")
  }
  if self.peek() == '#' {
    self.pos = self.pos + 1
    let tag = self.read_name()
    let opts = self.read_options()
    self.skip_ws()
    let standalone = if !self.eof() && self.peek() == '/' {
      self.pos = self.pos + 1
      self.skip_ws()
      true
    } else {
      false
    }
    if self.eof() || self.peek() != '}' {
      raise @spec.Refused::ParseError("unclosed MF2 markup #\{tag}")
    }
    self.pos = self.pos + 1
    return if standalone {
      MarkupStandalone(tag, opts)
    } else {
      MarkupOpen(tag, opts)
    }
  }
  if self.peek() == '/' {
    self.pos = self.pos + 1
    let tag = self.read_name()
    self.skip_ws()
    if self.eof() || self.peek() != '}' {
      raise @spec.Refused::ParseError("unclosed MF2 closing markup /\{tag}")
    }
    self.pos = self.pos + 1
    return MarkupClose(tag)
  }
  let expr = self.read_expr_body()
  if self.eof() || self.peek() != '}' {
    raise @spec.Refused::ParseError("unclosed MF2 expression")
  }
  self.pos = self.pos + 1
  Expr(expr)
}

///|
fn Mf2Cur::read_pattern(
  self : Mf2Cur,
  quoted : Bool,
) -> Array[Mf2Part] raise @spec.Refused {
  if quoted {
    if self.pos + 1 >= self.chars.length() ||
      self.chars[self.pos] != '{' ||
      self.chars[self.pos + 1] != '{' {
      raise @spec.Refused::ParseError(
        "expected '{{' to start MF2 quoted pattern",
      )
    }
    self.pos = self.pos + 2
  }
  let parts : Array[Mf2Part] = []
  let buf = StringBuilder()
  fn flush() -> Unit {
    let s = buf.to_string()
    if s != "" {
      parts.push(Text(s))
      buf.reset()
    }
  }
  while !self.eof() {
    let c = self.peek()
    if quoted &&
      c == '}' &&
      self.pos + 1 < self.chars.length() &&
      self.chars[self.pos + 1] == '}' {
      flush()
      self.pos = self.pos + 2
      return parts
    }
    if c == '\\' {
      self.pos = self.pos + 1
      if self.eof() {
        raise @spec.Refused::ParseError("dangling backslash in MF2 pattern")
      }
      let esc = self.peek()
      if esc == '\\' || esc == '{' || esc == '}' || esc == '|' {
        buf.write_char(esc)
        self.pos = self.pos + 1
      } else {
        raise @spec.Refused::ParseError("invalid MF2 escape \\\{esc}")
      }
    } else if c == '{' {
      flush()
      parts.push(self.read_placeholder())
    } else if c == '}' {
      raise @spec.Refused::ParseError("unescaped '}' in MF2 pattern")
    } else {
      buf.write_char(c)
      self.pos = self.pos + 1
    }
  }
  if quoted {
    raise @spec.Refused::ParseError("unclosed MF2 '{{' quoted pattern")
  }
  flush()
  parts
}

///|
fn Mf2Cur::starts_with_kw(self : Mf2Cur, kw : String) -> Bool {
  let kchars = kw.to_array()
  if self.pos + kchars.length() > self.chars.length() {
    return false
  }
  for i = 0; i < kchars.length(); i = i + 1 {
    if self.chars[self.pos + i] != kchars[i] {
      return false
    }
  }
  true
}
