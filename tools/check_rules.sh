#!/bin/sh
# Performance rules from the product spec. Prints offending lines and fails if any exist.
cd "$(dirname "$0")/.."
pattern='Timer\.|Timer\(|NSTimer|DispatchSourceTimer|repeatForever|TimelineView|BGTaskScheduler|BackgroundTasks|beginBackgroundTask|UIBackgroundModes|\.animation\([^,()]*\)$|Canvas \{|MTKView'
if grep -rnE "$pattern" App ShareExtension Shared Packages/Core/Sources Config --include='*.swift' --include='*.plist'; then
  echo "Rule violations found."
  exit 1
fi
echo "No timers, endless animations, continuous timelines or background tasks."
