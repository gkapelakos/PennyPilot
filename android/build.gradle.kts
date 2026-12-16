allprojects {
    repositories {
        google()
        mavenCentral()
        maven {
            url = uri("https://jitpack.io")
            content { includeGroup("cz.adaptech.tesseract4android") }
        }
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}

subprojects {
    // Fix JVM target compatibility for all subprojects (e.g. tflite_flutter)
    // This ensures both Java and Kotlin tasks use JVM 17
    afterEvaluate {
        if (plugins.hasPlugin("com.android.library")) {
            try {
                extensions.configure<com.android.build.gradle.LibraryExtension>("android") {
                    compileOptions {
                        sourceCompatibility = JavaVersion.VERSION_17
                        targetCompatibility = JavaVersion.VERSION_17
                    }
                }
            } catch (_: Exception) {}
        }
        tasks.withType<org.jetbrains.kotlin.gradle.tasks.KotlinCompile>().configureEach {
            compilerOptions {
                jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
            }
        }
    }

    // Helper function to force compileSdkVersion
    fun setCompileSdk() {
        if (project.plugins.hasPlugin("com.android.library") || project.plugins.hasPlugin("com.android.application")) {
            try {
                val android = project.extensions.getByName("android")
                // Try setting compileSdkVersion to 36
                val setCompileSdkVersion = android.javaClass.getMethod("setCompileSdkVersion", Int::class.javaPrimitiveType)
                setCompileSdkVersion.invoke(android, 36)
                println("Forced compileSdkVersion to 36 for ${project.name}")
            } catch (e: Exception) {
                // Try with String if Int fails
                try {
                    val android = project.extensions.getByName("android")
                    val setCompileSdkVersion = android.javaClass.getMethod("setCompileSdkVersion", String::class.java)
                    setCompileSdkVersion.invoke(android, "android-36")
                    println("Forced compileSdkVersion to android-36 for ${project.name}")
                } catch (e2: Exception) {
                    println("Failed to set compileSdkVersion for ${project.name}: ${e2.message}")
                }
            }
        }
    }

    // Apply configurations
    if (project.state.executed) {
        setCompileSdk()
    } else {
        project.afterEvaluate {
            setCompileSdk()
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
