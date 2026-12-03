module dssg.tmpl;

import std;
import dssg.expr;
import dssg.main;
import dssg.yaml;

T[U] with_(T, U)(T[U] orig, T[U] overrides) {
  auto res = orig.dup;
  foreach (key, value; overrides) res[key] = value;
  return res;
}

auto pop(T)(T s) {
  auto x = s.front;
  s.removeFront;
  return x;
}

class Directive {
  enum Type {
    Expr,   // args[0]
    For,    // obj, args[0], slot
    Embed,  // obj, args, layout
    Wrap,   // obj, args, slot, layout
    Slot,
    End,
    Comment,
  }

  Type type;
  string obj;
  Expr[] args;
  Template slot;
  Template layout;
}

class Template {
  Env meta;
  string[] fragments;
  Directive[] directives;

  string render(Env env, Template slot = null, Env slotEnv = null) {
    auto res = appender!string;
    env = env.with_(["meta": meta]);

    foreach (frag, drc; fragments.zip(directives)) {
      res ~= frag;
      with (drc.type) final switch (drc.type) {
        case Expr: res ~= env.eval(drc.args.front);
                   break;

        case For: foreach (e; env.eval(drc.args.front))
                    res ~= drc.slot.render(env.with_([drc.obj: e]));
                  break;

        case Embed: res ~= drc.layout.render(env.with_(["props": ArrayValue(drc.args)]));
                    break;

        case Wrap: res ~= drc.layout.render(env.with_(["props": ArrayValue(drc.args)]),
                                            drc.slot,
                                            env);
                   break;

        case Slot: res ~= slot.render(slotEnv);
                   break;

        case End: assert(false, "invalid template state");

        case Comment: break;
      }
    }
    res ~= fragments.back;

    return res[];
  }
}

auto parseFrontmatter(string content) {
  if (auto begin = content.matchFirst(ctRegex!`---\r?\n`))
    if (auto end = begin.post.matchFirst(ctRegex!`\n---\r?\n`))
      return tuple(end.pre.yamlMapToEnv, end.post);
  return tuple(new Env, content);
}

Expr[] parseArgs(string[] toks) {
  Expr[] res;
  if (!toks.empty) {
    enforce(toks.front == ",", "invalid Arguments list");
    toks = toks.drop(1);
  }
  while (!toks.empty) {
    auto (expr, rest) = toks.parseExpr;
    enforce(rest.empty || rest.front == ",", "invalid Arguments list");
    res ~= expr;
    toks = rest.drop(1);
  }
  return res;
}

Directive parseDirective(string s) in {
  assert(!s.strip.empty);
} do {
  auto drc = new Directive;

  s = s.stripLeft;
  if (s.startsWith("--")) {
    drc.type = Comment;
    return drc;
  }

  auto tokens = s.tokenize;
  with (drc.type) switch (tokens.front) {
    case "for": { enforce(tokens.length >= 4 && tokens[2] == "in", "invalid For directive");
                  auto (arg, rest) = tokens[3..$].parseExpr;
                  enforce(rest.empty, "invalid For directive");
                  drc.type = For;
                  drc.obj = tokens[1];
                  drc.args = [arg];
                  break; }

    case "embed": { enforce(tokens.length >= 2, "invalid Embed directive");
                    drc.type = Embed;
                    drc.obj = tokens[1];
                    drc.args = tokens[2..$].parseArgs;
                    break; }

    case "wrap": { enforce(tokens.length >= 2, "invalid Wrap directive");
                   drc.type = Wrap;
                   drc.obj = tokens[1];
                   drc.args = tokens[2..$].parseArgs;
                   break; }

    case "slot": drc.type = Slot;
                 break;

    case "end": drc.type = End;
                break;

    default: { auto (expr, rest) = tokens.parseExpr;
               enforce(rest.empty, "invalid Expression directive");
               drc.type = Expr;
               drc.args = [expr];
               break; }
  }

  return drc;
}

Template loadTemplate(string path) {
  static Template[string] cache;

  auto canon = path.buildNormalizedPath;
  if (canon in cache) return cache[canon];

  auto tmpl = new Template;
  cache[canon] = tmpl;

  auto (meta, content) = canon.readText.parseFrontmatter;
  tmpl.meta = meta;

  auto fragsStack = SList!(Appender!(string[]))(appender!(string[]));
  auto drcsStack = SList!(Appender!(Directive[]))(appender!(Directive[]));
  while (content.matchFirst(ctRegex!`\{\{\s*\S.*\}\}`)) {
    auto (head, _, bodyTail) = content.findSplit("{{").asTuple;
    auto (body, __, tail) = bodyTail.findSplit("}}").asTuple;

    auto drc = body.parseDirective;
    fragsStack.front ~= head;
    drcsStack.front ~= drc;
    content = tail;

    with (drc.type) {
      // load drc.layout
      if (drc.type == Embed || drc.type == Wrap) {
        drc.layout = canon.dirName.buildPath(drc.obj).loadTemplate;
      }
      // begin drc.slot
      if (drc.type == For || drc.type == Wrap) {
        fragsStack.insertFront(appender!(string[]));
        drcsStack.insertFront(appender!(Directive[]));
      }
      // end drc.slot
      if (drc.type == End) {
        auto slot = new Template;
        slot.fragments = fragsStack.pop[];
        slot.directives = drcsStack.pop[];
        drcsStack.front.back.slot = slot;
      }
    }
  }

  auto frags = fragsStack.pop;
  auto drcs = drcsStack.pop;
  enforce(fragsStack.empty && drcsStack.empty, "missing End directive");
  frags ~= content;
  tmpl.fragments = frags[];
  tmpl.directives = drcs[];

  return tmpl;
}

Env buildTemplateEnv(string[][string] dict) {
  Env env;
  foreach (key, value; dict)
    env[key] = ArrayValue(value);
  return env;
}

string processTemplate(string path, Env env) {
  return path.loadTemplate.render(env);
}
