# Machine setup (once per machine)

1. JDK 17+: `winget install Microsoft.OpenJDK.17`, then set the user
   `JAVA_HOME` to it.
2. FVM: unzip the release from github.com/btwld/fvm into
   `%LOCALAPPDATA%\Programs\fvm` and add that folder to PATH. Then run
   `fvm install` in this repo.
3. Android SDK: unzip the Android command-line tools to
   `C:\Android\Sdk\cmdline-tools\latest`, set the user `ANDROID_HOME=C:\Android\Sdk`,
   add `C:\Android\Sdk\platform-tools` to PATH, and run
   `.\tool\setup-android.ps1`. Keep the SDK out of `AppData`: the Claude
   desktop app's shells see a virtualized copy of it.
4. `fvm flutter config --android-sdk C:\Android\Sdk --jdk-dir <JDK path>`
5. On the tablet, turn on Developer options and USB debugging, plug it in, and
   accept the prompt.
