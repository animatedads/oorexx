# bsfenv.sh -- the environment for oodjsuite.sh.  Source it, after setting the four folders.
#   O  native ooRexx 5.3 (bin/ and lib/)          B  BSF4ooRexx (lib/ classes/ rexx/, see README.md)
#   J  oodialog-java after "sh build.sh" and "sh stage.sh"        P  the folder with OodJavaPlayer.class
# Coding: Claude (Fable 5.2).  30 Dec 2026.  CPL 1.0.
unset JAVA_TOOL_OPTIONS _JAVA_OPTIONS
: ${O:?} ${B:?} ${J:?} ${P:?}
JH=$(dirname $(dirname $(readlink -f $(which java))))
export PATH=$O/bin:$PATH
export LD_LIBRARY_PATH=$O/lib:$B/lib:$(dirname $(find $JH -name libjvm.so | head -1)):$JH/lib
export CLASSPATH=$P:$J/build/classes:$B/classes:.
export REXX_PATH=$J/build/kit:$B/rexx
