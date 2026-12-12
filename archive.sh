#!/bin/bash

VERSION=$(cat MIDICCFilter.xcodeproj/project.pbxproj | \
          grep -m1 'MARKETING_VERSION' | cut -d'=' -f2 | \
          tr -d ';' | tr -d ' ')
ARCHIVE_DIR=/Users/Larry/Library/Developer/Xcode/Archives/CommandLine

rm -rf ${ARCHIVE_DIR}/MIDICCFilter-v${VERSION}.xcarchive
cp -a MIDICCFilter.xcarchive ${ARCHIVE_DIR}/MIDICCFilter-v${VERSION}.xcarchive
cd MIDICCFilter.xcarchive && \
    zip -rq ../MIDICCFilter-v${VERSION}.zip MIDICCFilter.component
cd ..

echo "** ARCHIVE SUCCEEDED **"

