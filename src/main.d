module dssg.main;

import std;
import dssg.md;
import dssg.tmpl;

void processRoot(string src, string dest) {
  auto mds = appender!(string[]);
  auto htmls = appender!(string[]);
  auto assets = appender!(string[]);

  if (!dest.exists) dest.mkdir;

  foreach (dirEntry; src.dirEntries(SpanMode.breadth)) {
    auto srcPath = dirEntry.name;
    auto relPath = srcPath[src.length+1..$];
    auto destPath = dest.buildPath(relPath);

    if (dirEntry.isDir) {
      if (!destPath.exists) destPath.mkdir;
      continue;
    }

    switch (srcPath.extension) {
      case ".md":   mds ~= relPath;     break;
      case ".html": htmls ~= relPath;   break;
      default:      assets ~= relPath;  break;
    }
  }

  auto env = buildTemplateEnv([
    "mds": mds[],
    "htmls": htmls[],
    "assets": assets[],
  ]);

  foreach (md; mds)
    std.file.write(dest.buildPath(md).withExtension(".html"),
                   src.buildPath(md).processTemplate(env).processMarkdown);

  foreach (html; htmls)
    std.file.write(dest.buildPath(html),
                   src.buildPath(html).processTemplate(env));

  foreach (asset; assets)
    std.file.copy(src.buildPath(asset),
                  dest.buildPath(asset));
}

int main(string[] args) {
  // GetoptResult getoptRes;
  // try {
  //   getoptRes = getopt(
  //     args,
  //   );
  //   if (getoptRes.helpWanted) {
  //     defaultGetoptPrinter("usage: dssg [opts] <src> <dest>\nopts:", getoptRes.options);
  //     return 0;
  //   }
  //   if (args.length != 3) throw GetOptException;
  // } catch (GetOptException) {
  //   defaultGetoptPrinter("usage: dssg [opts] <src> <dest>\nopts:", getoptRes.options);
  //   return 1;
  // }

  auto src = args[1].buildNormalizedPath;
  auto dest = args[2].buildNormalizedPath;

  processRoot(src, dest);

  return 0;
}
