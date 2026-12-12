#!/usr/bin/env bash
# The owner reviews in the dark theme: the QA 39 repro runs dark.
xcrun simctl ui "${SIM_UDID:-booted}" appearance dark || true
