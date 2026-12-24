import assert from "node:assert/strict";
import {readdir, readFile} from "node:fs/promises";
import test from "node:test";

// VISUAL_SYSTEM.md 入面標明「完全廢棄」嘅元素唔可以返嚟。
const root = new URL("../", import.meta.url);
const read = (path) => readFile(new URL(path, root), "utf8");

async function swiftFiles(folder) {
  const names = await readdir(new URL(folder, root), {recursive: true});
  return Promise.all(
    names
      .filter((name) => name.endsWith(".swift"))
      .map(async (name) => ({
        path: `${folder}${name}`,
        source: (await read(`${folder}${name}`)).replace(/^\s*\/\/.*$/gmu, ""),
      })),
  );
}

const retired = [
  ["R01 confetti", /confetti/iu],
  ["R02 shimmer sweep", /\.shimmering\(|Shimmer(?:Card|Row|Modifier)/u],
  ["R03 grain texture", /organicBackground|OrganicBackground/u],
  ["R04 drag-gesture press scale", /pressScale\(|PressScaleModifier/u],
  ["R05 dimmed loading overlay", /LoadingOverlay/u],
  ["R06 labelled full-page spinner", /ProgressView\("/u],
  ["R07 system unavailable view", /ContentUnavailableView/u],
  ["R08 generic person avatar", /person\.crop\.circle\.fill/u],
  ["R09 legacy teal", /\.teal\b/u],
  ["R10 single universal curve", /\.smooth\(duration: 0\.24\)/u],
  ["R11 per-launch random avatar colour", /\.hashValue/u],
  ["R12 orphan placeholders", /ComingSoonView|ContributorBadge/u],
];

test("retired visual elements never return", async () => {
  const files = [
    ...(await swiftFiles("VetMap/Views/")),
    ...(await swiftFiles("VetMap/Utilities/")),
    ...(await swiftFiles("VetMapWidget/")),
    {path: "VetMap/ContentView.swift", source: await read("VetMap/ContentView.swift")},
  ].filter(({path}) => !path.endsWith("PremiumView.swift"));
  assert.ok(files.length > 30);

  for (const {path, source} of files) {
    for (const [name, pattern] of retired) {
      assert.doesNotMatch(source, pattern, `${name} returned in ${path}`);
    }
  }
});

test("every ambient animation respects Reduce Motion", async () => {
  for (const {path, source} of await swiftFiles("VetMap/Utilities/")) {
    if (/phaseAnimator|keyframeAnimator|TimelineView\(\.animation/u.test(source)) {
      assert.match(source, /reduceMotion/u, `${path} ignores Reduce Motion`);
    }
    assert.doesNotMatch(source, /repeatForever/u, path);
  }
});

function luminance([r, g, b]) {
  const linear = [r, g, b].map((v) => (v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4));
  return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2];
}
function contrast(a, b) {
  const [hi, lo] = [luminance(a), luminance(b)].sort((x, y) => y - x);
  return (hi + 0.05) / (lo + 0.05);
}

test("ink colours reach 4.5:1 on every surface in light and dark", async () => {
  const theme = await read("VetMap/ContentView.swift");
  const token = (name) => {
    const match = theme.match(
      new RegExp(`static let ${name} = dynamic\\(light: \\(([^)]+)\\), dark: \\(([^)]+)\\)\\)`, "u"),
    );
    assert.ok(match, `missing token ${name}`);
    return match.slice(1, 3).map((value) => value.split(",").map(Number));
  };
  for (const ink of ["primaryInk", "accentInk", "warningInk", "openInk"]) {
    for (const surface of ["screenBackground", "card", "surface"]) {
      [0, 1].forEach((mode) => {
        const [fg, bg] = [token(ink)[mode], token(surface)[mode]];
        const ratio = contrast(fg, bg);
        assert.ok(ratio >= 4.5, `${ink}/${surface}/${mode ? "dark" : "light"} ${ratio.toFixed(2)}`);
        // 淺色膠囊底（12% 同色）上嘅文字。
        const tinted = bg.map((value, i) => value * 0.88 + fg[i] * 0.12);
        if (surface === "card") {
          const chip = contrast(fg, tinted);
          assert.ok(chip >= 4.5, `${ink} chip/${mode ? "dark" : "light"} ${chip.toFixed(2)}`);
        }
      });
    }
  }
  const white = [1, 1, 1];
  for (const fill of [[0.64, 0.31, 0.02], [0.74, 0.33, 0.04], [0.29, 0.43, 0.48]]) {
    assert.ok(contrast(white, fill) >= 4.5, `white on ${fill} ${contrast(white, fill).toFixed(2)}`);
  }
  const avatar = await read("VetMap/Utilities/ClinicAvatar.swift");
  const swatches = [...avatar.matchAll(/Color\(red: ([\d.]+), green: ([\d.]+), blue: ([\d.]+)\)/gu)];
  assert.equal(swatches.length, 6);
  for (const swatch of swatches) {
    assert.ok(contrast(white, swatch.slice(1, 4).map(Number)) >= 4.5, swatch[0]);
  }
});

test("green stays reserved for clinics that are open now", async () => {
  for (const {path, source} of await swiftFiles("VetMap/Views/")) {
    if (path.includes("/Admin/") || path.endsWith("PremiumView.swift")) continue;
    assert.doesNotMatch(source, /(?:Color)?\.green\b/u, path);
  }
  const elements = await read("VetMap/Utilities/SignatureElements.swift");
  assert.match(elements, /isOpen \? AppTheme\.open : AppTheme\.primary/u);
});

test("new shared files are compiled by the app target", async () => {
  const project = await read("VetMap.xcodeproj/project.pbxproj");
  for (const name of ["VisualSystem.swift", "SignatureElements.swift"]) {
    assert.equal(project.match(new RegExp(`${name} in Sources \\*/,`, "gu"))?.length, 1, name);
  }
  assert.doesNotMatch(project, /ConfettiView|OrganicTexture|ComingSoonView|ContributorBadge/u);
});

test("a tab never gives its whole page one accessibility label", async () => {
  // SwiftUI 會將標籤傳落分頁入面每個元素，VoiceOver 就讀唔到真正內容。
  const content = await read("VetMap/ContentView.swift");
  const tabs = content.match(/TabView\(selection:[\s\S]*?\.tint\(AppTheme\.primaryInk\)/u)?.[0];
  assert.ok(tabs);
  assert.doesNotMatch(tabs, /\.accessibilityLabel\(/u);
});
