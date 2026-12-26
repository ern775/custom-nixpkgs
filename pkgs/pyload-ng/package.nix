{
  sources,
  lib,
  stdenv,
  python3Packages,
  autoPatchelfHook,
}:
let
  # prebuilt wheels for the modules nixpkgs doesn't have
  wheel =
    source: args:
    python3Packages.buildPythonPackage (
      {
        inherit (source) pname version src;
        format = "wheel";
      }
      // args
    );

  aia-chaser = wheel sources.aia-chaser {
    dependencies = with python3Packages; [
      cachetools
      certifi
      cryptography
      tenacity
    ];
  };
  flask-themes2 = wheel sources.flask-themes2 {
    dependencies = [ python3Packages.flask ];
  };
  mini-racer = wheel sources.mini-racer {
    nativeBuildInputs = [ autoPatchelfHook ];
    buildInputs = [ stdenv.cc.cc.lib ];
  };

  flask-session = python3Packages.flask-session.overridePythonAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      substituteInPlace pyproject.toml \
        --replace-fail "flit_core<4" "flit_core"
    '';
  });
in
python3Packages.buildPythonApplication {
  pname = "pyload-ng";
  version = "0.5.0b3-unstable-${sources.pyload.date}";
  inherit (sources.pyload) src;
  pyproject = true;

  build-system = with python3Packages; [
    setuptools
    python3Packages.wheel
  ];
  pythonRelaxDeps = true;

  dependencies = [
    aia-chaser
    flask-themes2
    mini-racer
    flask-session
  ]
  ++ (with python3Packages; [
    beautifulsoup4
    bitmath
    certifi
    cheroot
    colorlog
    cryptography
    defusedxml
    filetype
    flask
    flask-babel
    flask-caching
    flask-compress
    flask-wtf
    packaging
    pillow
    pycurl
    pydantic
    pyfcm
    pyopenssl
    semver
    send2trash
    setuptools
    slixmpp
  ]);

  doCheck = false;

  meta = {
    description = "Download manager with a web interface";
    homepage = "https://pyload.net";
    license = lib.licenses.agpl3Only;
    mainProgram = "pyload";
    platforms = [ "x86_64-linux" ];
  };
}
