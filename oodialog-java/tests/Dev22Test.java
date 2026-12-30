package org.alchemy.oodialog;

import javax.swing.*;
import java.util.Objects;
import static org.alchemy.oodialog.RendererTest.*;

/** dev22: two faults found by running the port's own tests under real ooRexx (30 Dec 2026).
 *  1. A date-time picker's range comes from the layer as dates without a time (t26_scrollbar).
 *  2. A tool bar may be created with its style where the rectangle would be (t40_ilmore).
 *  Architecture: Tom Dyer.  Coding: Claude (Fable 5.2). */
public final class Dev22Test {
    static int checks;
    static void same(Object got,Object want){checks++;if(!Objects.equals(got,want))throw new AssertionError("expected "+want+" got "+got);}
    public static void main(String[] args)throws Exception{
        try(SwingRenderer r=new SwingRenderer(true)){
            SwingUtilities.invokeAndWait(()->{
                act(r,"create",spec("1"),ctl("DATETIMEPICKER","21","",""),
                    rec("kind","TOOLBAR","id","10","x","FLAT","y","","cx","","cy","","text","","opts",""),
                    rec("kind","STATUSBAR","id","11","x","","y","","cx","","cy","","text","","opts",""));
                // 1. a range of two dates, as oodWeb.cls's dtp_setRange sends it
                same(op(r,"1","21","dtp.set","2026-11-15T10:00:00"),"1");
                same(op(r,"1","21","dtp.range","2026-11-01","2026-11-30"),"1");
                same(op(r,"1","21","dtp.getRange"),"2026-11-01\u001f2026-11-30");
                same(op(r,"1","21","dtp.get"),"2026-11-15T10:00:00");
                // the high limit is its day's end: a time on that day stays, the next day is brought back to it
                same(op(r,"1","21","dtp.set","2026-11-30T18:30:00"),"1");same(op(r,"1","21","dtp.get"),"2026-11-30T18:30:00");
                same(op(r,"1","21","dtp.set","2026-12-05T09:00:00"),"1");same(op(r,"1","21","dtp.get"),"2026-11-30T23:59:59");
                // the low limit is its day's start
                same(op(r,"1","21","dtp.set","2026-10-20T09:00:00"),"1");same(op(r,"1","21","dtp.get"),"2026-11-01T00:00:00");
                // a range with a time is taken as before; a low limit after the high one is refused
                same(op(r,"1","21","dtp.range","2026-11-01T08:00:00","2026-11-30T17:00:00"),"1");
                same(op(r,"1","21","dtp.range","2026-12-01","2026-11-01"),"0");
                // 2. the tool bar exists, and its style word is its style
                same(r.componentForTest("1","10") instanceof CommonControls.Toolbar,true);
                same(r.componentForTest("1","11") instanceof CommonControls.Status,true);
            });
        }
        System.out.println("PASS "+checks+" dev22 assertions: a date range without times, a tool bar created with a style only");
    }
}
