module dssg.yaml;

import dyaml;
import dssg.expr;

Env yamlMapToEnv(string yaml) {
  Env env;
  try {
    auto node = Loader.fromString(yaml).load;
    foreach (pair; node.mapping)
      env[pair.key.as!string] = Value(pair.value.as!string);
  } catch (LoaderException) {
    // invalid frontmatter
  }
  return env;
}
