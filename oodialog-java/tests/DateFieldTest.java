package org.alchemy.oodialog;
import javax.swing.*;
import java.awt.event.*;
import java.util.Objects;
import static org.alchemy.oodialog.RendererTest.*;

/** Field-by-field editing of a date picker at its edges (dev28, asked for by the clarify chat, REQ-00018001).
    Architecture: Tom Dyer.  Coding: Claude (Sonnet 5.6).  31 Dec 2026.  CPL 1.0. */
public final class DateFieldTest {
    static int checks;
    static void same(Object got,Object want){checks++;if(!Objects.equals(got,want))throw new AssertionError("expected ["+want+"] got ["+got+"]");}
    static SwingRenderer r;static CommonControls.DateTime t;
    static String o(String name,String...a){return op(r,"1","101","dtp."+name,a);}
    static void key(int... keys){for(int vk:keys)r.routeKey(new KeyEvent(t.fieldView,KeyEvent.KEY_PRESSED,0,0,vk,KeyEvent.CHAR_UNDEFINED));}
    static void shows(String want){same(t.shownText(),want);}
    public static void main(String[]args)throws Exception{
        try(SwingRenderer renderer=new SwingRenderer(true)){
            r=renderer;act(r,"create",spec("1"),ctl("DATETIMEPICKER","101","","SHOWNONE"),ctl("BUTTON","1","OK","DEFAULT"));
            SwingUtilities.invokeAndWait(()->{
                t=(CommonControls.DateTime)r.componentForTest("1","101");
                o("format","MM/dd/yyyy");o("set","2024-02-15T10:00:00");shows("02/15/2024");
                // a day that February has not: the second digit starts the day again
                key(KeyEvent.VK_RIGHT,KeyEvent.VK_3,KeyEvent.VK_1);shows("02/01/2024");
                // Left and Right stop at the ends
                key(KeyEvent.VK_LEFT,KeyEvent.VK_LEFT,KeyEvent.VK_LEFT,KeyEvent.VK_UP);shows("03/01/2024");
                key(KeyEvent.VK_RIGHT,KeyEvent.VK_RIGHT,KeyEvent.VK_RIGHT,KeyEvent.VK_RIGHT,KeyEvent.VK_UP);shows("03/01/2025");
                // the program changes the date while a field is half typed: the next digit starts the field again
                o("set","2024-05-10T10:00:00");key(KeyEvent.VK_LEFT,KeyEvent.VK_1);shows("05/01/2024");
                o("set","2024-05-10T10:00:00");key(KeyEvent.VK_2);shows("05/02/2024");
                // range limits hold for keys, digits and the spinner's arrows
                o("range","2024-05-05T00:00:00","2024-05-20T23:59:59");o("set","2024-05-20T10:00:00");
                key(KeyEvent.VK_UP);shows("05/20/2024");
                key(KeyEvent.VK_3);shows("05/05/2024");key(KeyEvent.VK_0);shows("05/20/2024");   // day 3 is held at the low limit, day 30 at the high
                o("set","2024-05-20T10:00:00");same(t.spinner.getNextValue()==null?"":CommonControls.DateTime.local((java.util.Date)t.spinner.getNextValue()).toLocalDate().toString(),"2024-05-20");
                // the box of "none": no key changes the date while it is clear
                t.check.doClick(0);same(o("valid"),"0");String before=o("get");key(KeyEvent.VK_UP,KeyEvent.VK_1);same(o("get"),before);
                t.check.doClick(0);same(o("valid"),"1");
            });
        }
        System.out.println("PASS "+checks+" date field assertions");
    }
}
