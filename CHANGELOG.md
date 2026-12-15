# [1.1.0](https://github.com/ionic-team/ion-ios-native-islands/compare/1.0.1...1.1.0) (2026-12-15)


### Bug Fixes

* create launch frame islands at their cached size ([76beaab](https://github.com/ionic-team/ion-ios-native-islands/commit/76beaab03b2858730961c695abd8fb167b3eef4c))
* keep the last launch record through layouts sent before the page creates its islands ([54711ea](https://github.com/ionic-team/ion-ios-native-islands/commit/54711ea6784bcae5585c97aa260ddfd6b1a55ca7))
* save only the screen an app opens on as its launch frame ([#1](https://github.com/ionic-team/ion-ios-native-islands/issues/1)) ([1a37940](https://github.com/ionic-team/ion-ios-native-islands/commit/1a37940b29639587a571bd5cace5a7b0f1d96039))
* show the launch frame when a cached type registers after the container installs ([0ecd69c](https://github.com/ionic-team/ion-ios-native-islands/commit/0ecd69c35ec22462d6066068616afdc10a042704))


### Features

* build the launch frame before the WebView exists ([affae85](https://github.com/ionic-team/ion-ios-native-islands/commit/affae85b37ee36573478804f63ab5587e7b34b58))
* name an island's view by its test ID ([1a12a54](https://github.com/ionic-team/ion-ios-native-islands/commit/1a12a54219f7048986d8e4cee6f6f908976e4fc6))


### Performance Improvements

* check what the page sends by its Core Foundation types ([602e35e](https://github.com/ionic-team/ion-ios-native-islands/commit/602e35ef0d4947866d2c6dbbdee3611ae1f6da3f))

## [1.0.1](https://github.com/ionic-team/ion-ios-native-islands/compare/1.0.0...1.0.1) (2026-11-30)


### Bug Fixes

* name the island when its motion path is refused ([fa01c9f](https://github.com/ionic-team/ion-ios-native-islands/commit/fa01c9f141eb205951cb01da69f990d5d4d57e15))
* refuse numbers too large to compute with and params nested too deeply to walk ([5ae2648](https://github.com/ionic-team/ion-ios-native-islands/commit/5ae264844e9f27568d0dc676c9c1ff4e30f7c00f))

# 1.0.0 (2026-11-25)


### Bug Fixes

* **ios:** let touches an island declines reach the page ([7b02ca6](https://github.com/ionic-team/ion-ios-native-islands/commit/7b02ca6e5accd14305717bb8fa4b0f07a4b70824))
* **ios:** pass a touch an island declines to the island under it ([f1b78c1](https://github.com/ionic-team/ion-ios-native-islands/commit/f1b78c107d8ef6b6693a03e18f6fc26b3ce2a2cb))
* replace a component's factory when it is registered again ([775c80a](https://github.com/ionic-team/ion-ios-native-islands/commit/775c80adc174605ba1e90ae57a66e54a956b128b))
* stabilize native island container layout ([4daaaf8](https://github.com/ionic-team/ion-ios-native-islands/commit/4daaaf8a3f84ad6ba88e45508caf3b58c95abe62))


### Features

* add native motion, sticky regions, paint fence, and pane cutouts ([ce48492](https://github.com/ionic-team/ion-ios-native-islands/commit/ce48492a9b845fb608544231a67be1ba16962627))
* follow scroll-linked motion, perspective and sticky scrollers natively ([496e48d](https://github.com/ionic-team/ion-ios-native-islands/commit/496e48d3c1ae2738d42169ddaacd07ac28e7dcbe))
* keep the WebView where the app put it ([7f896d8](https://github.com/ionic-team/ion-ios-native-islands/commit/7f896d8c07ec04fb5d90c50be7171881b6f63a02))
* tag islands for native transitions and ask for ProMotion frame rates ([c7272c4](https://github.com/ionic-team/ion-ios-native-islands/commit/c7272c495e8c889e91fc0e42059fec6076bd7279))


### Performance Improvements

* **ios:** look for the paint fence marker where it paints ([12011c6](https://github.com/ionic-team/ion-ios-native-islands/commit/12011c6745b14e3821559bef40db5316c08b1fbd))

# Changelog

## [Unreleased]

- Initial iOS composition runtime for Native Islands.
