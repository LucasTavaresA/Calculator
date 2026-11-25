{
	description = "Calculator build environment for linux, macos, windows and android";

	inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

	outputs =
		{ nixpkgs, ... }:
		let
			system = "x86_64-linux";

			pkgs = import nixpkgs {
				inherit system;
				config = {
					android_sdk.accept_license = true;
					allowUnfree = true;
				};
			};

			ndkVersion = "27.2.12479018";
			workloadVersion = "10.0.404";

			android = pkgs.androidenv.composeAndroidPackages {
				cmdLineToolsVersion = "19.0";
				platformToolsVersion = "37.0.3";
				buildToolsVersions = [ "36.0.0" ];
				platformVersions = [ "36" ];
				includeNDK = true;
				ndkVersions = [ ndkVersion ];
			};

			dotnet = pkgs.dotnetCorePackages.sdk_10_0;
			jdk = pkgs.temurin-bin-21;
			mingw = pkgs.pkgsCross.mingwW64.buildPackages;
			# gcc links its thread library, -static needs the archive
			mcfgthreads = pkgs.pkgsCross.mingwW64.windows.mcfgthreads;

			fhs = pkgs.buildFHSEnv {
				name = "calculator";

				targetPkgs = p: [
					dotnet
					jdk
					android.androidsdk

					p.gnumake
					p.curl
					p.zip
					p.rcodesign
					p.gcc
					p.binutils
					p.pkg-config
					p.patch
					p.git
					p.which
					p.gnutar
					p.gzip
					p.unzip
					p.icu
					p.openssl
					p.zlib

					# raylib linux
					p.xorgproto
					p.libx11
					p.libxcursor
					p.libxrandr
					p.libxinerama
					p.libxi
					p.libxext
					p.libxrender
					p.libxfixes
					p.libGL

					# raylib windows
					mingw.gcc
					mingw.binutils
				];

				extraOutputsToInstall = [ "dev" ];

				profile = ''
					ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"

					export DOTNET_CLI_HOME="$ROOT/.nix/dotnet"
					export NUGET_PACKAGES="$ROOT/.nix/nuget"
					export DOTNET_CLI_TELEMETRY_OPTOUT=1
					export DOTNET_NOLOGO=1
					export DOTNET_SKIP_FIRST_TIME_EXPERIENCE=1
					# The sdk bundles packs patched to run on nix only
					export NetCoreTargetingPackRoot="$ROOT/.nix/packs"
					mkdir -p "$NetCoreTargetingPackRoot"
					export PrunePackageTargetingPackRoots="${dotnet}/share/dotnet/packs"

					unset _JAVA_OPTIONS JAVA_TOOL_OPTIONS JDK_JAVA_OPTIONS
					export JAVA_HOME="${jdk}"

					export ANDROID_HOME="${android.androidsdk}/libexec/android-sdk"
					export ANDROID_SDK_ROOT="$ANDROID_HOME"
					export ANDROID_NDK="$ANDROID_HOME/ndk/${ndkVersion}"

					export NIX_LDFLAGS_x86_64_w64_mingw32="-L${mcfgthreads}/lib"

					if [ ! -d "$DOTNET_CLI_HOME/.dotnet/packs/Microsoft.Android.Ref.36" ]; then
						dotnet workload install android --version ${workloadVersion}
						# install removes the packs it installs, repair brings them back
						dotnet workload repair
					fi
				'';
			};
		in
		{
			devShells.${system}.default = fhs.env;
			packages.${system}.default = fhs;
		};
}
