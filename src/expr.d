module dssg.expr;

import std;
import std.ascii: isWhite;
import std.sumtype: This;

alias Value = SumType!(string, long, Expr, This[], This[string]);
alias Env = Value[string];

struct Expr {
  enum Type {
    Symbol,
  }
}

auto ArrayValue(T)(T[] a) => Value(a.map!Value.array);

auto printable(string s) {
  s = s.stripLeft;
  auto tail = s.find!isWhite;
  return tuple(s[0..$-tail.length], tail);
}

auto parseInt(string s) {
  if (auto res = s.matchFirst(ctRegex!`^-?\d+`)) {
    return tuple(res, s.drop(res.length));
  }
  enforce(false, "invalid Integer");
}

auto parseStr(string s) in {
  assert(!s.startsWith('"'));
} do {
  s = s.stripLeft;

  auto tail = s.drop(1);
  while (true) {
    auto quo = tail.matchFirst(ctRegex!`\\*"`);
    enforce(quo, "unclosed quote");
    tail = quo.post;
    if (quo.hit.length % 2) break;
  }

  auto escaped = s[1..$-tail.length-1];
  // todo: unescape
  return tuple(escaped, tail);
}

string[] tokenize(string s) {
  auto res = appender!(string[]);
  s.strip;
  while (!s.empty) {
    s.stripLeft;

    if ("(),[]".canFind(s.front)) {
      res ~= s.front;
      s = s.drop(1);
      continue;
    }

    if (s.front == '"') {
       
    }

    if (auto num = s.matchFirst(ctRegex!`^-?\d+`)) {
      res ~= num;
      s = s.drop(num.length);
      enforce(s.front.isWhite || "),]".canFind(s.front), "invalid Number token");
      continue;
    }

    // find until whitespace or (),[]
  }
  return res[];
}

auto parseExpr(string[] toks) {
  return tuple(null, a);
}

auto eval(Env env, string expr) {
  return [Value("1")];
}
