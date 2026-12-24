.pragma library

const DISTRO_GLYPHS = {
    "arch": "",  // nf-linux-archlinux U+F303
    "cachyos": "",  // nf-linux-cachyos U+F385
    "endeavouros": "",  // nf-linux-endeavour U+F322
    "manjaro": "",  // nf-linux-manjaro U+F312
    "garuda": "",  // nf-linux-garuda U+F337
    "artix": "",  // nf-linux-artix U+F31F
    "arcolinux": "",  // nf-linux-arcolinux U+F346
    "archcraft": "",  // nf-linux-archcraft U+F345
    "archlabs": "",  // nf-linux-archlabs U+F31E
    "parabola": "",  // nf-linux-parabola U+F340
    "hyperbola": "",  // nf-linux-hyperbola U+F33A
    "biglinux": "",  // nf-linux-biglinux U+F347
    "debian": "",  // nf-linux-debian U+F306
    "ubuntu": "",  // nf-linux-ubuntu U+F31B
    "pop": "",  // nf-linux-pop_os U+F32A
    "linuxmint": "",  // nf-linux-linuxmint U+F30E
    "elementary": "",  // nf-linux-elementary U+F309
    "zorin": "",  // nf-linux-zorin U+F32F
    "kali": "",  // nf-linux-kali_linux U+F327
    "parrot": "",  // nf-linux-parrot U+F329
    "raspbian": "",  // nf-linux-raspberry_pi U+F315
    "deepin": "",  // nf-linux-deepin U+F321
    "mx": "",  // nf-linux-mxlinux U+F33F
    "devuan": "",  // nf-linux-devuan U+F307
    "tails": "",  // nf-linux-tails U+F343
    "trisquel": "",  // nf-linux-trisquel U+F344
    "postmarketos": "",  // nf-linux-postmarketos U+F374
    "fedora": "",  // nf-linux-fedora U+F30A
    "nobara": "",  // nf-linux-nobara U+F380
    "rhel": "",  // nf-linux-redhat U+F316
    "centos": "",  // nf-linux-centos U+F304
    "rocky": "",  // nf-linux-rocky_linux U+F32B
    "almalinux": "",  // nf-linux-almalinux U+F31D
    "opensuse-tumbleweed": "",  // nf-linux-tumbleweed U+F37D
    "opensuse-leap": "",  // nf-linux-leap U+F37E
    "opensuse": "",  // nf-linux-opensuse U+F314
    "suse": "",  // nf-linux-opensuse U+F314
    "nixos": "",  // nf-linux-nixos U+F313
    "gentoo": "",  // nf-linux-gentoo U+F30D
    "void": "",  // nf-linux-void U+F32E
    "alpine": "",  // nf-linux-alpine U+F300
    "slackware": "",  // nf-linux-slackware U+F318
    "solus": "",  // nf-linux-solus U+F32D
    "guix": "",  // nf-linux-gnu_guix U+F325
    "qubes": "",  // nf-linux-qubesos U+F342
    "mageia": "",  // nf-linux-mageia U+F310
    "openwrt": "",  // nf-linux-openwrt U+F382
    "freebsd": "",  // nf-linux-freebsd U+F30C
    "openbsd": ""  // nf-linux-openbsd U+F328
};

const DISTRO_FALLBACK_GLYPH = "";  // nf-linux-tux U+F31A

function splitTokens(value) {
    return String(value).toLowerCase().split(/\s+/).filter(Boolean);
}

function unquote(value) {
    const quote = value.charAt(0);
    if ((quote !== "\"" && quote !== "'") || value.length < 2 || value.charAt(value.length - 1) !== quote)
        return value;
    const inner = value.substring(1, value.length - 1);
    return quote === "\"" ? inner.replace(/\\([\\"$`])/g, "$1") : inner;
}

function parseOsRelease(text) {
    const values = {};
    for (const line of String(text).split(/\r?\n/)) {
        const match = /^\s*(\w+)\s*=(.*)$/.exec(line);
        if (match)
            values[match[1]] = unquote(match[2].trim());
    }
    return { id: (values.ID ?? "").toLowerCase(), idLike: splitTokens(values.ID_LIKE ?? ""), prettyName: values.PRETTY_NAME ?? "" };
}

// hasOwnProperty, not `in`: "constructor" would otherwise match Object.prototype.
function hasGlyph(token) {
    return Object.prototype.hasOwnProperty.call(DISTRO_GLYPHS, token);
}

function distroGlyph(id, idLike) {
    const likes = Array.isArray(idLike) ? idLike : splitTokens(idLike || "");
    const token = [String(id || "").trim(), ...likes].map(name => String(name).toLowerCase()).find(hasGlyph);
    return token === undefined ? DISTRO_FALLBACK_GLYPH : DISTRO_GLYPHS[token];
}
