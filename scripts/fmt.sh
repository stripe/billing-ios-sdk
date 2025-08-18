#!/bin/bash

set -e
set -x

swift-format --in-place --recursive ./Tests
swift-format --in-place --recursive ./Sources
swift-format --in-place --recursive ./ExampleSDKApp
cd example-backend && npm run format