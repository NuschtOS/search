{ callPackage, dart-sass, path, lib, stdenv, nodejs_24, fetchPnpmDeps, pnpmConfigHook }:

{ config, data }:

let
  manifest = lib.importJSON ../package.json;
  # pin pnpm version to avoid hash mismatches with differing pnpm versions
  # on nixos stable and unstable
  pnpm = callPackage (path + "/pkgs/development/tools/pnpm/generic.nix") {
    version = "11.27.0";
    hash = "sha256-QKMlFaJVB/jyJt+74lOA4vBTlEwuzGTAwcuYtBy7ke8=";
    knownVulnerabilities = [ ];
    nodejs = null;
  };
in
stdenv.mkDerivation (finalAttrs: {
  pname = manifest.name;
  inherit (manifest) version;

  src = lib.cleanSourceWith {
    filter = name: _: ((!lib.hasSuffix ".nix" name) && (baseNameOf name) != "node_modules");
    src = ./..;
  };

  __structuredAttrs = true;
  strictDeps = true;

  postPatch = ''
    substituteInPlace src/index.html \
      --replace-fail '##TITLE##' ${lib.escapeShellArg config.title}

    # remove development files
    rm -rf public/data
    cp -r ${data} public/data

    cat << EOF >src/app/core/config.json
    ${builtins.toJSON config}
    EOF
  '';

  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs) pname version src;
    inherit pnpm;
    fetcherVersion = 5;
    hash = "sha256-8sdkwjGY2PH9LUI7YAWRuvpIhSKykS9sTmn0TkVIggs=";
  };

  nativeBuildInputs = [
    dart-sass
    nodejs_24
    pnpm
    pnpmConfigHook
  ];

  __darwinAllowLocalNetworking = true;

  buildPhase = ''
    substituteInPlace node_modules/.pnpm/sass-embedded@*/node_modules/sass-embedded/dist/lib/src/compiler-path.js \
      --replace-fail 'compilerCommand = (() => {' 'compilerCommand = (() => { return ["dart-sass"];'

    pnpm run build:ci --base-href ${config.baseHref}
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp -rL ./dist/browser/* $out/
    cp ./dist/3rdpartylicenses.txt $out
    ${lib.optionalString (!config.hashLocation) ''
      # support for GitHub Pages and other 404.html-respecting static hosts
      cp $out/index.html $out/404.html
    ''}
    runHook postInstall
  '';

  passthru = {
    inherit config data pnpm;
  };
})
