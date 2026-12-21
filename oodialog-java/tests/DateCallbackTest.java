package org.alchemy.oodialog;
import javax.swing.*;
import java.awt.*;
import java.awt.event.*;
import java.util.Objects;
import static org.alchemy.oodialog.RendererTest.*;

public final class DateCallbackTest {
    static final String FS="\u001f";
    static int checks;
    static void same(Object got,Object want){checks++;if(!Objects.equals(got,want))throw new AssertionError("expected ["+want+"] got ["+got+"]");}
    static String o(SwingRenderer r,String name,String...a){return op(r,"1","101","dtp."+name,a);}
    static void event(SwingRenderer r,String name,String value){same(r.pollEvent("50"),"1"+FS+"NOTIFY"+FS+"101"+FS+name+FS+value);}
    static void key(SwingRenderer r,Component c,int vk){same(r.routeKey(new KeyEvent(c,KeyEvent.KEY_PRESSED,0,0,vk,KeyEvent.CHAR_UNDEFINED)),true);}
    public static void main(String[]args)throws Exception{
        try(SwingRenderer r=new SwingRenderer(true)){
            act(r,"create",spec("1"),ctl("DATETIMEPICKER","101","","SHOWNONE CANPARSE"),ctl("BUTTON","1","OK","DEFAULT"));
            for(String name:new String[]{"FORMATQUERY","FORMAT","WMKEYDOWN","DATETIMECHANGE","USERSTRING"})same(act(r,"sub","1","101",name),"1");
            String leap="2024-02-29T13:14:15",next="2024-03-01T13:14:15";
            same(o(r,"set",leap),"1");same(o(r,"format","X 'X literal' yyyy XX X"),"1");
            event(r,"FORMATQUERY","X XX");event(r,"FORMAT",leap+FS+"X XX");
            same(o(r,"cbSize","X","90"),"1");same(o(r,"cbSize","XX","120"),"1");
            same(o(r,"cb","X","Leap α"),"1");same(o(r,"cb","XX","Week 9"),"1");
            same(r.pollEvent("20"),"");
            CommonControls.DateTime t=(CommonControls.DateTime)r.componentForTest("1","101");
            SwingUtilities.invokeAndWait(()->{
                JLabel first=(JLabel)t.fieldView.getComponent(0);same(first.getText(),"Leap α");same(first.getPreferredSize().width,90);
                int repeats=0;StringBuilder text=new StringBuilder();for(Component c:t.fieldView.getComponents()){JLabel l=(JLabel)c;text.append(l.getText());if(l.getText().equals("Leap α"))repeats++;}
                same(repeats,2);same(text.toString(),"Leap α X literal 2024 Week 9 Leap α");
            });
            same(o(r,"set",leap),"1");event(r,"FORMAT",leap+FS+"X XX");same(r.pollEvent("20"),"");
            SwingUtilities.invokeAndWait(()->key(r,t.fieldView,KeyEvent.VK_UP));event(r,"WMKEYDOWN","X"+FS+leap+FS+"38");
            same(o(r,"get"),leap);same(o(r,"setUser",next),"1");event(r,"DATETIMECHANGE",next+FS+"1");event(r,"FORMAT",next+FS+"X XX");
            same(o(r,"setUser",next),"1");same(r.pollEvent("20"),"");
            SwingUtilities.invokeAndWait(()->{key(r,t.fieldView,KeyEvent.VK_RIGHT);key(r,t.fieldView,KeyEvent.VK_RIGHT);key(r,t.fieldView,KeyEvent.VK_ENTER);});event(r,"WMKEYDOWN","XX"+FS+next+FS+"13");
            SwingUtilities.invokeAndWait(()->{key(r,t.fieldView,KeyEvent.VK_F2);same(t.parse.getText(),"Leap α X literal 2024 Week 9 Leap α");t.parse.setText("tomorrow");key(r,t.parse,KeyEvent.VK_ENTER);same(t.parse,null);});
            event(r,"USERSTRING",next+FS+"tomorrow");
            SwingUtilities.invokeAndWait(()->{key(r,t.fieldView,KeyEvent.VK_F2);t.parse.setText("discard");key(r,t.parse,KeyEvent.VK_ESCAPE);});same(r.pollEvent("20"),"");
            same(o(r,"format","XX"),"1");event(r,"FORMATQUERY","XX");event(r,"FORMAT",next+FS+"XX");
            SwingUtilities.invokeAndWait(()->{same(((JLabel)t.fieldView.getComponent(0)).getText(),"");});
            same(o(r,"format","yyyy-MM-dd"),"1");same(r.pollEvent("20"),"");
            SwingUtilities.invokeAndWait(()->{JFormattedTextField field=((JSpinner.DateEditor)t.spinner.getEditor()).getTextField();same(field.getText(),"2024-03-01");key(r,field,KeyEvent.VK_F2);t.parse.setText("Friday");key(r,t.parse,KeyEvent.VK_ENTER);same(((JSpinner.DateEditor)t.spinner.getEditor()).getTextField().getText(),"2024-03-01");});
            event(r,"USERSTRING",next+FS+"Friday");
            same(o(r,"format","MM X"),"1");event(r,"FORMATQUERY","X");event(r,"FORMAT",next+FS+"X");
            SwingUtilities.invokeAndWait(()->key(r,t.fieldView,KeyEvent.VK_4));String april="2024-04-01T13:14:15";event(r,"DATETIMECHANGE",april+FS+"1");event(r,"FORMAT",april+FS+"X");
            same(o(r,"range","2024-01-01T00:00:00","2024-03-31T23:59:59"),"1");event(r,"FORMAT","2024-03-31T23:59:59"+FS+"X");same(r.pollEvent("20"),"");
        }
        System.out.println("PASS "+checks+" date callback assertions");
    }
}
