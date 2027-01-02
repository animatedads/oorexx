#!/bin/sh
# Compile with JDK 21; the Java compiler module also works on trimmed images.
set -eu
cd "$(dirname "$0")"
mkdir -p build/classes build/tests
java -m jdk.compiler/com.sun.tools.javac.Main -encoding UTF-8 -d build/classes src/org/alchemy/oodialog/*.java
java -m jdk.compiler/com.sun.tools.javac.Main -encoding UTF-8 -cp build/classes -d build/tests tests/*.java
java -Djava.awt.headless=true -cp build/classes:build/tests org.alchemy.oodialog.RendererTest
java -Djava.awt.headless=true -cp build/classes:build/tests org.alchemy.oodialog.ViewsTest
java -Djava.awt.headless=true -cp build/classes:build/tests org.alchemy.oodialog.GdiTest
java -Djava.awt.headless=true -cp build/classes:build/tests org.alchemy.oodialog.InputResizeTest
java -Djava.awt.headless=true -cp build/classes:build/tests org.alchemy.oodialog.CommonControlsTest
java -Djava.awt.headless=true -cp build/classes:build/tests org.alchemy.oodialog.EditorBandTipTest
java -Djava.awt.headless=true -cp build/classes:build/tests org.alchemy.oodialog.ImageListTest
java -Djava.awt.headless=true -cp build/classes:build/tests org.alchemy.oodialog.ViewInteractionTest
java -Djava.awt.headless=true -cp build/classes:build/tests org.alchemy.oodialog.FileDropTest
java -Djava.awt.headless=true -cp build/classes:build/tests org.alchemy.oodialog.StandardControlsTest
java -Djava.awt.headless=true -cp build/classes:build/tests org.alchemy.oodialog.DateCallbackTest
java -Djava.awt.headless=true -cp build/classes:build/tests org.alchemy.oodialog.IconImageTest
java -Djava.awt.headless=true -cp build/classes:build/tests org.alchemy.oodialog.Layer411Test
java -Djava.awt.headless=true -cp build/classes:build/tests org.alchemy.oodialog.DeliveryTest
java -Djava.awt.headless=true -cp build/classes:build/tests org.alchemy.oodialog.BarEventsTest
java -Djava.awt.headless=true -cp build/classes:build/tests org.alchemy.oodialog.SvgImageTest
java -Djava.awt.headless=true -cp build/classes:build/tests org.alchemy.oodialog.BackdropTest
java -Djava.awt.headless=true -cp build/classes:build/tests org.alchemy.oodialog.PdfPreviewTest
java -Djava.awt.headless=true -cp build/classes:build/tests org.alchemy.oodialog.TrackbarPaintTest
java -Djava.awt.headless=true -cp build/classes:build/tests org.alchemy.oodialog.RebarDragTest
java -Djava.awt.headless=true -cp build/classes:build/tests org.alchemy.oodialog.NestedBackdropTest
java -Djava.awt.headless=true -cp build/classes:build/tests org.alchemy.oodialog.ColourTest
java -Djava.awt.headless=true -cp build/classes:build/tests org.alchemy.oodialog.RegionalDateTest
java -Djava.awt.headless=true -cp build/classes:build/tests org.alchemy.oodialog.TriCheckTest
java -Djava.awt.headless=true -cp build/classes:build/tests org.alchemy.oodialog.Dev22Test
java -Djava.awt.headless=true -cp build/classes:build/tests org.alchemy.oodialog.DateFieldTest
java -Djava.awt.headless=true -cp build/classes:build/tests org.alchemy.oodialog.WrapTest
java -Djava.awt.headless=true -cp build/classes:build/tests org.alchemy.oodialog.SoundTest
# with the display if there is one that answers: Swing's own mouse code needs it
if [ -n "${DISPLAY:-}" ] && java -cp build/classes:build/tests org.alchemy.oodialog.StylesTest probe >/dev/null 2>&1; then H=false; else H=true; fi
java -Djava.awt.headless=$H -cp build/classes:build/tests org.alchemy.oodialog.StylesTest
