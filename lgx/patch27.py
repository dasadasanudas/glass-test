# Run 27 (macOS 27 Golden Gate): reuses the run-5 edits (patch5.py) and the run-7 public style switch.
# Scenes: two full-mode frames (every buffer, the textures the glass shader samples), public styles and
# system variants with frames, then uniform-only sweeps over variants 0..24 and heights, light and dark.
# One Liquid Glass slider value per run (lgx/cap27.txt).
import sys
src = open('lgx/patch5.py').read()
src = src.replace('static int gNoHL = 0;', 'static int gNoHL = 0;\nstatic long gStyle = -1;')
old = '    if (variant >= 0) { @try { [g setValue:@(variant) forKey:@"_variant"]; }'
new = ('    if (gStyle >= 0) { @try { [g setValue:@(gStyle) forKey:@"style"]; } @catch (NSException *e) { LF(@"style ex %@", [e reason]); } }\n'
       '    if (variant >= 0) { @try { [g setValue:@(variant) forKey:@"_variant"]; }')
assert old in src
src = src.replace(old, new)
old2 = '  pump(0.8);\n  LF(@"SCENE %@ variant=%ld multi=%d'
new2 = '  pump(0.8);\n  LF(@"STYLE %@ style=%@ variant=%@", tag, D(KV([views objectAtIndex:0], @"style")), D(KV([views objectAtIndex:0], @"_variant")));\n  LF(@"SCENE %@ variant=%ld multi=%d'
assert old2 in src
src = src.replace(old2, new2)
METH = r'''static void lgxMethods(Class c, NSString *tag) {
  for (; c && c != [NSView class] && c != [NSObject class]; c = class_getSuperclass(c)) {
    unsigned n = 0; Method *ms = class_copyMethodList(c, &n);
    NSMutableString *m = [NSMutableString stringWithFormat:@"METHODS %@ %s (%u):", tag, class_getName(c), n];
    for (unsigned i = 0; i < n; i++) [m appendFormat:@" %s", sel_getName(method_getName(ms[i]))];
    free(ms); LS(m);
  }
}
'''
old3 = 'static void setDark(int dk) {'
assert old3 in src
src = src.replace(old3, METH + old3)
NEW_MAIN = r'''  // ===== run 27 =====
  lgxMethods(NSClassFromString(@"NSGlassEffectView"), @"view");
  LF(@"TINTDEF %@ args=%@", [[NSUserDefaults standardUserDefaults] objectForKey:@"NSGlassTintAmount"], [[[NSProcessInfo processInfo] arguments] componentsJoinedByString:@" "]);
  gLight = 0;
  { CGRect one[] = { CGRectMake(50, 64, 600, 72) }; double r1[] = { 16.2 };
    gStyle = 0; sceneMulti(@"full0_600x72", pat1, CGSizeMake(700, 200), one, r1, 1, -1, 1);
    gStyle = 1; sceneMulti(@"full1_600x72", pat1, CGSizeMake(700, 200), one, r1, 1, -1, 1); }
  gLight = 1;
  { double sz[3][2] = {{64, 64}, {164, 164}, {600, 260}};
    for (int st = 0; st <= 1; st++) for (int i = 0; i < 3; i++) {
      double w = sz[i][0], h = sz[i][1], H = h > 180 ? 440 : 200;
      CGRect one[] = { CGRectMake(w < 600 ? 100 : 50, floor((H - h) / 2), w, h) };
      double r1[] = { MIN(0.225 * MIN(w, h), MIN(w, h) / 2) };
      gStyle = st;
      sceneMulti([NSString stringWithFormat:@"pub%d_%gx%g", st, w, h], pat1, CGSizeMake(700, H), one, r1, 1, -1, 1);
    } }
  gStyle = -1;
  { long fv[] = {0, 1, 2, 3, 5, 6, 9, 11, 15, 20};
    for (int i = 0; i < 10; i++) { CGRect one[] = { CGRectMake(50, 64, 600, 72) }; double r1[] = { 24 };
      sceneMulti([NSString stringWithFormat:@"var%ld_600x72", fv[i]], pat1, CGSizeMake(700, 200), one, r1, 1, fv[i], 1); } }
  setDark(1);
  { CGRect one[] = { CGRectMake(50, 64, 600, 72) }; double r1[] = { 16.2 }, r2[] = { 24 };
    gStyle = 0; sceneMulti(@"pubd0_600x72", pat1, CGSizeMake(700, 200), one, r1, 1, -1, 1);
    gStyle = 1; sceneMulti(@"pubd1_600x72", pat1, CGSizeMake(700, 200), one, r1, 1, -1, 1);
    gStyle = -1;
    long fv[] = {0, 2, 3, 6, 11};
    for (int i = 0; i < 5; i++) sceneMulti([NSString stringWithFormat:@"vard%ld_600x72", fv[i]], pat1, CGSizeMake(700, 200), one, r2, 1, fv[i], 1); }
  setDark(0);
  // uniform sweeps (no readbacks)
  gLight = 2;
  { double hs[] = {64, 28, 140, 20, 36, 44, 52, 72, 100, 200};
    for (int i = 0; i < 10; i++) for (long v = 0; v <= 24; v++) { double H = hs[i];
      scene([NSString stringWithFormat:@"sw_h%g_v%ld", H, v], pat1, CGSizeMake(700, 240), CGRectMake(50, floor((240 - H) / 2), 600, H), MIN(24.0, H / 2), v, 1, strategy);
      if (i == 0 && v == 24) { setDark(1);
        for (long u = 0; u <= 24; u++) scene([NSString stringWithFormat:@"swd_h64_v%ld", u], pat1, CGSizeMake(700, 240), CGRectMake(50, 88, 600, 64), 24, u, 1, strategy);
        setDark(0); } }
    double ws[] = {64, 100, 300};
    for (int i = 0; i < 3; i++) scene([NSString stringWithFormat:@"sww%g_h64_v3", ws[i]], pat1, CGSizeMake(700, 240), CGRectMake(50, 88, ws[i], 64), 24, 3, 1, strategy); }
  gLight = 0;
  LF(@"DONE");
  return 0;
} }
'''
i = src.index("MAIN = r'''")
j = src.index("'''", i + len("MAIN = r'''")) + 3
src = src[:i] + 'MAIN = r' + "'''" + NEW_MAIN + "'''" + src[j:]
exec(compile(src, 'patch5_run27', 'exec'))
