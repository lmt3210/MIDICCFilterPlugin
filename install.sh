#!/bin/bash

INSTALL_DIR=/Users/Larry/Library/Audio/Plug-Ins/Components

rm -rf ${INSTALL_DIR}/MIDICCFilter.component
cp -a MIDICCFilter.xcarchive/MIDICCFilter.component ${INSTALL_DIR}

echo "** INSTALL SUCCEEDED **"

