pluginManagement { repositories { google(); mavenCentral(); gradlePluginPortal() } }
dependencyResolutionManagement { repositories { google(); mavenCentral() } }
rootProject.name = "CheryControl"
include(":app", ":chery-sdk")
project(":chery-sdk").projectDir = file("../sdk/chery-vehicle-sdk/android")

include(":watch")
