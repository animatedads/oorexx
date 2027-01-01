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
                    ctl("EDIT","30","one two",""),ctl("STATIC","50","Click me","NOTIFY"),ctl("SCROLLBAR","40","",""),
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
                // dev23: the clipboard call of winsystm.cls (headless: the renderer's own text)
                same(act(r,"clipboard","empty",""),"0");same(act(r,"clipboard","has",""),"0");same(act(r,"clipboard","get",""),"");
                same(act(r,"clipboard","set","Gr\u00fc\u00dfe \u2603"),"0");same(act(r,"clipboard","has",""),"1");
                same(act(r,"clipboard","get",""),"Gr\u00fc\u00dfe \u2603");
                same(act(r,"clipboard","empty",""),"0");same(act(r,"clipboard","get",""),"");
                // dev23: an edit control's WM_COPY, WM_CUT, WM_PASTE use that clipboard
                javax.swing.text.JTextComponent ed=(javax.swing.text.JTextComponent)r.componentForTest("1","30");
                act(r,"msg","1","30","177","0","3");act(r,"msg","1","30","769","0","0");same(act(r,"clipboard","get",""),"one");
                act(r,"msg","1","30","177","3","7");act(r,"msg","1","30","768","0","0");same(ed.getText(),"one");same(act(r,"clipboard","get","")," two");
                act(r,"msg","1","30","177","0","0");act(r,"msg","1","30","770","0","0");same(ed.getText()," twoone");
            });
            // dev23: a scroll bar control's keys send their code and SB_ENDSCROLL also at the range's ends (t57_sbarend)
            while(!r.pollEvent("0").isEmpty()){}
            int[] keys={java.awt.event.KeyEvent.VK_LEFT,java.awt.event.KeyEvent.VK_PAGE_UP,java.awt.event.KeyEvent.VK_HOME,java.awt.event.KeyEvent.VK_END,java.awt.event.KeyEvent.VK_DOWN,java.awt.event.KeyEvent.VK_PAGE_DOWN};
            String[] codes={"0","2","6","7","1","3"};
            for(int i=0;i<keys.length;i++){
                final int k=keys[i];
                SwingUtilities.invokeAndWait(()->{java.awt.Component bar=r.componentForTest("1","40");
                    same(r.routeKey(new java.awt.event.KeyEvent(bar,java.awt.event.KeyEvent.KEY_PRESSED,System.currentTimeMillis(),0,k,java.awt.event.KeyEvent.CHAR_UNDEFINED)),true);});
                same(r.pollEvent("200"),"1\u001fSB\u001f40\u001f"+codes[i]+"\u001f0");same(r.pollEvent("200"),"1\u001fSB\u001f40\u001f8\u001f0");
            }
            same(r.pollEvent("0"),"");
            // dev25: childAt outside the dialog answers nothing; a static text with NOTIFY sends its click
            same(op(r,"1","0","childAt","-50","-50"),"");same(op(r,"1","0","childAt","6","7").isEmpty(),false);
            SwingUtilities.invokeAndWait(()->{java.awt.Component st=r.componentForTest("1","50");
                st.dispatchEvent(new java.awt.event.MouseEvent(st,java.awt.event.MouseEvent.MOUSE_CLICKED,System.currentTimeMillis(),0,2,2,1,false,java.awt.event.MouseEvent.BUTTON1));});
            same(r.pollEvent("200"),"1\u001fCMD\u001f50\u001f0\u001f");
            // dev26: the tool bar and the status bar are named for tests that read Swing's tree
            SwingUtilities.invokeAndWait(()->{same(r.componentForTest("1","10").getName(),"ood-tb");same(r.componentForTest("1","11").getName(),"ood-stb");});
        }
        System.out.println("PASS "+checks+" dev22 assertions: a date range without times, a tool bar created with a style only, the clipboard call, scroll bar keys, childAt outside, a static text click, bar names");
    }
}
