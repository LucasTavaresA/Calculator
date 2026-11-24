# Calculator

Crossplatform calculator

https://github.com/user-attachments/assets/1c413f65-0729-42fa-8684-5183473134a3

## Installation

[<img src="https://github.com/machiav3lli/oandbackupx/blob/034b226cea5c1b30eb4f6a6f313e4dadcbb0ece4/badge_github.png"
    alt="Get it on GitHub"
    height="80">](https://github.com/lucastavaresa/calculator/releases)

## Build

```sh
git clone --recurse-submodules https://github.com/LucasTavaresA/Calculator.git
cd Calculator
make
```

### Build with nix

The flake provides everything needed to build for linux, windows and android

```sh
nix develop
make run
make release-windows
make release-android
```

Everything is built when missing or outdated, use `make -B <target>` to force a rebuild

The first `nix develop` installs the dotnet android workload, tools and packages are kept in `.nix/`

### Build on debian with docker

This builds in a debian container, get you the executable and delete everything

```sh
make release-debian
make release-debian CONTAINER=podman # to use podman
```

## Credits

Made with [raylib](https://www.raylib.com/), used [Raylib-cs](https://github.com/ChrisDill/Raylib-cs) bindings

Font: [Iosevka](https://github.com/be5invis/Iosevka)

Icons: [Google Material Icons](https://fonts.google.com/icons)
