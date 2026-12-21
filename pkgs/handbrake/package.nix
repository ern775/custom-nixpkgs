# HandBrake bundles patched copies of some libraries. They are rebuilt here
# from nixpkgs with the same versions and patches as upstream's contrib/.
{
  lib,
  stdenv,
  source,
  fetchurl,
  writeText,
  autoAddDriverRunpath,

  # Build tools
  autoconf,
  automake,
  libtool,
  m4,
  pkg-config,
  python3,

  # Libraries patched by HandBrake
  ffmpeg_9-full,
  svt-av1,
  x265,

  # Video and containers
  dav1d,
  libjpeg_turbo,
  libogg,
  libtheora,
  libvpx,
  nv-codec-headers-13,
  x264,
  zimg,

  # Audio
  lame,
  libopus,
  libvorbis,
  speex,
  useFdk ? false,
  fdk_aac,

  # Text and subtitles
  fontconfig,
  freetype,
  fribidi,
  harfbuzz,
  libass,
  libiconv,

  # Optical media
  libbluray,
  libdvdcss,
  libdvdnav,
  libdvdread,
  libudfread,

  # Other
  jansson,
  libxml2,
  numactl,
  xz,

  # GTK GUI
  useGtk ? !stdenv.hostPlatform.isDarwin,
  gettext,
  glib,
  gst_all_1,
  gtk4,
  hicolor-icon-theme,
  meson,
  ninja,
  wrapGAppsHook4,

  # Tests
  runCommand,
  testers,
}:

let
  inherit (source) src version;
  inherit (lib) optional optionals optionalString;

  applyContribPatches = name: dir: ''
    for p in ${src}/contrib/${name}/*.patch; do
      patch -d ${dir} -p1 < "$p"
    done
  '';

  ffmpeg-hb = ffmpeg_9-full.overrideAttrs (old: {
    version = "9.1";
    src = fetchurl {
      url = "https://ffmpeg.org/releases/ffmpeg-9.1.tar.bz2";
      hash = "sha256-G6l48hqc3zUGqYr7a0EPYsQqciWwiVL/Q3IEFW3+e+8=";
    };
    # FFmpeg 9.1 has no OpenGL output
    configureFlags = lib.subtractLists [ "--enable-opengl" "--disable-opengl" ] old.configureFlags;
    # openapv is fixed upstream, and HandBrake doesn't need the Chromium API
    patches = lib.filter (
      p:
      let
        name = p.name or "";
      in
      !(lib.hasInfix "openapv" name || lib.hasInfix "first_dts" name)
    ) old.patches;
    postPatch = (old.postPatch or "") + applyContribPatches "ffmpeg" ".";
  });

  svt-av1-hb = svt-av1.overrideAttrs (old: {
    version = "4.3.1";
    src = fetchurl {
      url = "https://github.com/HandBrake/HandBrake-contribs/releases/download/contribs2/SVT-AV1-4.3.1.tar.gz";
      hash = "sha256-rZT0gct0ghrxg/N/RTP8UjJLdv+9mOx3I+KCurDPn8Q=";
    };
    postPatch = (old.postPatch or "") + applyContribPatches "svt-av1" ".";
  });

  x265-hb = x265.overrideAttrs (old: {
    version = "4.4";
    src = fetchurl {
      url = "https://github.com/Multicorewareinc/x265/releases/download/4.4/x265_4.4.tar.gz";
      hash = "sha256-szsYE1GwBJlMwCqStNJPOJwtZmyvXtuKlqQ0IuCYmu4=";
    };
    sourceRoot = "x265_4.4/source";
    patches = [ ];
    postPatch = (old.postPatch or "") + applyContribPatches "x265" "..";
  });

  versionFile = writeText "version.txt" ''
    URL=${src.meta.homepage}.git
    HASH=${src.rev}
    SHORTHASH=${lib.substring 0 9 src.rev}
    TAG=${version}
    TAG_HASH=${src.rev}
    REV=0
    BRANCH=
    REMOTE=${src.meta.homepage}.git
    DATE=1970-01-01 00:00:01 +0000
  '';
in
stdenv.mkDerivation (finalAttrs: {
  pname = "handbrake";
  inherit version src;

  postPatch = ''
    install -Dm444 ${versionFile} version.txt

    patchShebangs scripts

    substituteInPlace libhb/hb.c \
      --replace-fail 'return hb_version;' 'return "${version}";'

    # Use nixpkgs dependencies instead of contrib
    sed -i '/MODULES += contrib/d' make/include/main.defs
    sed -e 's/^[[:space:]]*\(meson\|ninja\|nasm\)[[:space:]]*= ToolProbe.*$//g' \
        -e '/    ## Additional library and tool checks/,/    ## MinGW specific library and tool checks/d' \
        -i make/configure.py
  ''
  + optionalString stdenv.hostPlatform.isDarwin ''
    sed -e '/xcodebuild = ToolProbe/s/abort=.\+)/abort=False)/' -i make/configure.py
  ''
  + optionalString useGtk ''
    patchShebangs gtk/data

    substituteInPlace gtk/module.rules \
      --replace-fail '$(MESON.exe)' 'meson' \
      --replace-fail '$(NINJA.exe)' 'ninja'
    substituteInPlace gtk/meson.build \
      --replace-fail "hb_dir / 'libhb', hb_dir / 'contrib/include'" "hb_dir / 'libhb'"
    substituteInPlace gtk/data/post_install.py \
      --replace-fail gtk-update-icon-cache gtk4-update-icon-cache
  '';

  nativeBuildInputs = [
    autoAddDriverRunpath
    autoconf
    automake
    libtool
    m4
    pkg-config
    python3
  ]
  ++ optionals useGtk [
    gettext
    meson
    ninja
    wrapGAppsHook4
  ];

  buildInputs = [
    dav1d
    ffmpeg-hb
    fontconfig
    freetype
    fribidi
    harfbuzz
    jansson
    lame
    libass
    libbluray
    libdvdcss
    libdvdnav
    libdvdread
    libiconv
    libjpeg_turbo
    libogg
    libopus
    libtheora
    libudfread
    libvorbis
    libvpx
    libxml2
    speex
    svt-av1-hb
    x264
    x265-hb
    xz
    zimg
  ]
  ++ optionals stdenv.hostPlatform.isLinux [
    numactl
    nv-codec-headers-13
  ]
  ++ optionals useGtk [
    glib
    gst_all_1.gst-libav
    gst_all_1.gst-plugins-bad
    gst_all_1.gst-plugins-base
    gst_all_1.gst-plugins-good
    gst_all_1.gstreamer
    gtk4
    hicolor-icon-theme
  ]
  ++ optional useFdk fdk_aac;

  configureFlags = [
    "--disable-df-fetch"
    "--disable-df-verify"
  ]
  ++ optional (!useGtk) "--disable-gtk"
  ++ optional useFdk "--enable-fdk-aac"
  ++ optional stdenv.hostPlatform.isDarwin "--disable-xcode"
  ++ optional stdenv.hostPlatform.isx86 "--harden";

  env.NIX_LDFLAGS = "-lx265";

  # meson and ninja only build the GTK subproject
  dontUseMesonConfigure = true;
  dontUseMesonInstall = true;
  dontUseNinjaBuild = true;
  dontUseNinjaInstall = true;

  makeFlags = [ "--directory=build" ];

  passthru = {
    inherit ffmpeg-hb x265-hb;

    tests = {
      basic-conversion =
        let
          # Big Buck Bunny example, licensed under CC Attribution 3.0.
          testMkv = fetchurl {
            url = "https://github.com/Matroska-Org/matroska-test-files/blob/cf0792be144ac470c4b8052cfe19bb691993e3a2/test_files/test1.mkv?raw=true";
            hash = "sha256-CZajCf8glZELnTDVJTsETWNxVCl9330L2n863t9a3cE=";
          };
        in
        runCommand "${finalAttrs.pname}-${version}-basic-conversion" { nativeBuildInputs = [ finalAttrs.finalPackage ]; } ''
          mkdir -p $out
          cd $out
          HandBrakeCLI -i ${testMkv} -o test.mp4 -e x264 -q 20 -B 160
          test -e test.mp4
          HandBrakeCLI -i ${testMkv} -o test.mkv -e x264 -q 20 -B 160
          test -e test.mkv
        '';

      version = testers.testVersion {
        package = finalAttrs.finalPackage;
        command = "HandBrakeCLI --version";
      };
    };
  };

  meta = {
    homepage = "https://handbrake.fr/";
    description = "Tool for converting video files and ripping DVDs";
    longDescription = ''
      Tool for converting and remuxing video files
      into selection of modern and widely supported codecs
      and containers. Very versatile and customizable.
      Package provides:
      CLI - `HandbrakeCLI`
      GTK GUI - `ghb`
    '';
    license = lib.licenses.gpl2Only;
    maintainers = with lib.maintainers; [
      Anton-Latukha
      wmertens
    ];
    mainProgram = "HandBrakeCLI";
    platforms = with lib.platforms; unix;
    broken = stdenv.hostPlatform.isDarwin; # https://github.com/NixOS/nixpkgs/pull/297984#issuecomment-2016503434
  };
})
