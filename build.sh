#!/bin/bash

DERIVED_DIR=/Users/Larry/Library/Developer/Xcode/DerivedData
BUILD_DIR=${DERIVED_DIR}/MIDICCFilter-*
PRODUCTS_DIR=${DERIVED_DIR}/MIDICCFilter-*/Build/Products/Development

rm -f make.log
touch make.log
rm -rf ${BUILD_DIR}

echo "Building MIDICCFilter" 2>&1 | tee -a make.log

xcodebuild -project MIDICCFilter.xcodeproj clean 2>&1 | tee -a make.log

if ! [ -z $1  ] && [ $1 == "debug" ]; then
    xcodebuild -project MIDICCFilter.xcodeproj \
        GCC_PREPROCESSOR_DEFINITIONS='${inherited} LT_AU_DEBUG=1' \
        -scheme "MIDICCFilter" build 2>&1 | tee -a make.log
else
    xcodebuild -project MIDICCFilter.xcodeproj \
        -scheme "MIDICCFilter" build 2>&1 | tee -a make.log
fi

cp -a ${PRODUCTS_DIR} ./MIDICCFilter.xcarchive
rm -rf /Users/Larry/Library/Developer/Xcode/DerivedData/MIDICCFilter*

