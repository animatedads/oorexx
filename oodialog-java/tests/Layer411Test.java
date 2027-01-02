package org.alchemy.oodialog;

import javax.swing.*;
import javax.swing.text.*;
import java.awt.*;
import java.awt.event.*;
import java.util.Objects;
import static org.alchemy.oodialog.RendererTest.*;

public final class Layer411Test {
    static final String FS="\u001f";
    static int checks;
    static void same(Object actual,Object expected){checks++;if(!Objects.equals(actual,expected))throw new AssertionError("expected ["+expected+"] got ["+actual+"]");}
    static String o(SwingRenderer r,String id,String name,String...a){return op(r,"1",id,name,a);}
    static void sub(SwingRenderer r,String id,String...names){for(String name:names)same(act(r,"sub","1",id,name),"1");}
    static void event(SwingRenderer r,String id,String name,String data){same(r.pollEvent("50"),"1"+FS+"NOTIFY"+FS+id+FS+name+FS+data);}
    static void key(JComponent c,int vk,int modifiers,int location){KeyEvent e=new KeyEvent(c,KeyEvent.KEY_PRESSED,0,modifiers,vk,KeyEvent.CHAR_UNDEFINED,location);for(KeyListener l:c.getKeyListeners())l.keyPressed(e);}
    static void route(SwingRenderer r,JComponent c,int vk,int phase){same(r.routeKey(new KeyEvent(c,phase,0,0,vk,KeyEvent.CHAR_UNDEFINED)),true);}
    public static void main(String[] args)throws Exception{
        try(SwingRenderer r=new SwingRenderer(true)){
            act(r,"create",spec("1"),ctl("EDIT","100","","MULTILINE"),ctl("EDIT","101","",""),ctl("COMBO","102","","DROPDOWN"),ctl("LIST","103","","MULTI KEYINPUT"),ctl("TRACKBAR","104","",""),ctl("LISTVIEW","105","","REPORT"),ctl("TREEVIEW","106","",""),ctl("DATETIMEPICKER","107","",""),ctl("MONTHCALENDAR","108","",""),ctl("STATUSBAR","109","",""),ctl("TAB","110","",""),ctl("BUTTON","111","Go",""));
            same(o(r,"0","move","-200","-50"),"1");same(o(r,"0","reposition"),"0");same(o(r,"0","rect").startsWith("0 0 "),true);
            same(o(r,"101","pointFont","Monospaced","10","BI"),"1");SwingUtilities.invokeAndWait(()->{Font f=r.componentForTest("1","101").getFont();same(f.getName(),"Monospaced");same(f.isBold(),true);same(f.isItalic(),true);});
            same(o(r,"100","setText","line\n".repeat(50)),"1");SwingUtilities.invokeAndWait(()->{JTextArea t=(JTextArea)r.componentForTest("1","100");JScrollPane p=(JScrollPane)t.getParent().getParent();p.setSize(150,90);p.doLayout();p.getViewport().doLayout();t.setSize(t.getPreferredSize());p.getViewport().setViewPosition(new Point(0,0));});
            same(msg(r,"100",0xce,0,0),"0");same(msg(r,"100",0xb6,0,2),"1");same(msg(r,"100",0xce,0,0),"2");
            same(msg(r,"100",0xd3,3,20<<16|10),"0");same(msg(r,"100",0xd4,0,0),Integer.toString(20<<16|10));
            same(o(r,"101","setText","hello world"),"1");same(msg(r,"101",0xb1,0,5),"1");same(msg(r,"101",0x301,0,0),"0");same(msg(r,"101",0xb1,11,11),"1");same(msg(r,"101",0x302,0,0),"0");same(o(r,"101","getText"),"hello worldhello");
            same(msg(r,"101",0xb1,0,6),"1");same(msg(r,"101",0x300,0,0),"0");same(o(r,"101","getText"),"worldhello");
            same(o(r,"101","setText",""),"1");SwingUtilities.invokeAndWait(()->{JTextComponent t=(JTextComponent)r.componentForTest("1","101");t.replaceSelection("a");t.replaceSelection("b");});same(msg(r,"101",0xc6,0,0),"1");same(msg(r,"101",0xc7,0,0),"1");same(o(r,"101","getText"),"");same(msg(r,"101",0xc7,0,0),"1");same(o(r,"101","getText"),"ab");
            same(msg(r,"102",0x15b,0,0),"0");same(msg(r,"102",0x15e,300,0),"0");same(msg(r,"102",0x15d,0,0),"300");
            for(String v:new String[]{"a","b","c","d","e"})o(r,"103","add",v);
            same(msg(r,"103",0x195,70,0),"0");same(msg(r,"103",0x19b,1,3<<16|1),"0");same(o(r,"103","selItems"),"2 3 4");
            same(msg(r,"103",0x19b,0,2<<16|2),"0");same(o(r,"103","selItems"),"2 4");sub(r,"103","VKEYTOITEM");
            SwingUtilities.invokeAndWait(()->r.routeKey(new KeyEvent(r.componentForTest("1","103"),KeyEvent.KEY_PRESSED,0,0,KeyEvent.VK_B,'b')));event(r,"103","VKEYTOITEM","66"+FS+"1");
            same(msg(r,"104",0x406,0,20<<16),"0");same(msg(r,"104",0x416,0,0),"4");same(msg(r,"104",0x415,0,10),"4");same(msg(r,"104",0x416,0,0),"10");
            same(msg(r,"104",0x404,0,15),"1");same(msg(r,"104",0x404,0,5),"1");same(msg(r,"104",0x404,0,99),"0");same(msg(r,"104",0x410,0,0),"4");same(msg(r,"104",0x403,0,0),"5");same(msg(r,"104",0x403,1,0),"15");same(msg(r,"104",0x409,0,0),"0");same(msg(r,"104",0x410,0,0),"2");same(msg(r,"104",0x414,5,0),"0");same(msg(r,"104",0x410,0,0),"2");/* dev35, TBM_SETTICFREQ: of use only with TBS_AUTOTICKS (was 5) */
            sub(r,"104","TRACK");SwingUtilities.invokeAndWait(()->{JComponent c=r.componentForTest("1","104");route(r,c,KeyEvent.VK_PAGE_DOWN,KeyEvent.KEY_PRESSED);route(r,c,KeyEvent.VK_PAGE_DOWN,KeyEvent.KEY_RELEASED);route(r,c,KeyEvent.VK_HOME,KeyEvent.KEY_PRESSED);route(r,c,KeyEvent.VK_HOME,KeyEvent.KEY_RELEASED);});
            event(r,"104","TRACK","10"+FS+"PAGEDOWN");event(r,"104","TRACK","10"+FS+"ENDTRACK");event(r,"104","TRACK","0"+FS+"TOP");event(r,"104","TRACK","0"+FS+"ENDTRACK");
            sub(r,"105","INSERTED","CHANGING","DELETE","DELETEALL","KEYDOWNEX");
            same(o(r,"105","lv.insCol","-1","Name"+FS+"100"),"0");same(o(r,"105","lv.insRow","-1","One"),"0");same(o(r,"105","lv.insRow","-1","Two"),"1");event(r,"105","INSERTED","0");event(r,"105","INSERTED","1");
            same(o(r,"105","lv.state","1","SELECT"),"1");event(r,"105","CHANGING","1");
            SwingUtilities.invokeAndWait(()->key(r.componentForTest("1","105"),KeyEvent.VK_X,InputEvent.SHIFT_DOWN_MASK,KeyEvent.KEY_LOCATION_STANDARD));
            event(r,"105","KEYDOWNEX","88"+FS+"1 0 0"+FS+"numOff capsOff lShift scrollOff");
            same(msg(r,"105",0x1047,0,400),"-1");same(msg(r,"105",0x1048,0,0),"400");same(msg(r,"105",0x1014,1,2),"1");same(Integer.parseInt(msg(r,"105",0x1028,0,0))>0,true);same(Integer.parseInt(msg(r,"105",0x1033,0,0))>65536,true);
            same(o(r,"105","lv.del","0"),"1");event(r,"105","DELETE","0");same(o(r,"105","lv.clear"),"1");event(r,"105","DELETEALL","");
            sub(r,"106","SELCHANGING","SELCHANGED","DELETE","KEYDOWNEX");same(o(r,"106","tv.ins","0","LAST","pear"),"1");same(o(r,"106","tv.ins","0","LAST","apple"),"2");same(o(r,"106","tv.ins","1","LAST","child"),"3");
            same(o(r,"106","tv.select","2"),"1");event(r,"106","SELCHANGING","0"+FS+"2"+FS+"UNKNOWN");event(r,"106","SELCHANGED","0"+FS+"2"+FS+"UNKNOWN");
            same(o(r,"106","tv.select","1"),"1");event(r,"106","SELCHANGING","2"+FS+"1"+FS+"UNKNOWN");event(r,"106","SELCHANGED","2"+FS+"1"+FS+"UNKNOWN");
            same(o(r,"106","tv.select","2"),"1");event(r,"106","SELCHANGING","1"+FS+"2"+FS+"UNKNOWN");event(r,"106","SELCHANGED","1"+FS+"2"+FS+"UNKNOWN");
            same(msg(r,"106",0x1113,0,0xffff0000),"1");same(o(r,"106","tv.special","ROOT"),"2");same(msg(r,"106",0x1106,0,0),"19");same(msg(r,"106",0x1107,30,0),"0");same(msg(r,"106",0x1106,0,0),"30");same(Integer.parseInt(msg(r,"106",0x1110,0,0))>0,true);
            SwingUtilities.invokeAndWait(()->key(r.componentForTest("1","106"),KeyEvent.VK_Q,0,KeyEvent.KEY_LOCATION_STANDARD));event(r,"106","KEYDOWNEX","81"+FS+"0 0 0"+FS+"numOff capsOff scrollOff");
            same(o(r,"106","tv.del","1"),"1");event(r,"106","DELETE","3");event(r,"106","DELETE","1");same(o(r,"106","tv.clear"),"1");event(r,"106","DELETE","2");
            same(msg(r,"105",0x2007,5,0),"6");same(msg(r,"105",0x2008,0,0),"5");same(msg(r,"105",0x2005,0,0),"1");same(msg(r,"105",0x2006,0,0),"0");
            same(msg(r,"107",0x1009,123,0),"0");same(msg(r,"107",0x100a,0,0),"123");same(msg(r,"108",0x1004,1,0),"1");same(msg(r,"108",0x1004,3,0),"0");same(msg(r,"108",0x1014,2,0),"1");same(msg(r,"108",0x1013,0,0),"2");
            sub(r,"108","RELEASED");SwingUtilities.invokeAndWait(()->{CommonControls.Month m=(CommonControls.Month)r.componentForTest("1","108");for(MouseListener l:m.cells[10].getMouseListeners())l.mouseReleased(new MouseEvent(m.cells[10],MouseEvent.MOUSE_RELEASED,0,0,3,3,1,false,MouseEvent.BUTTON1));});event(r,"108","RELEASED","");
            sub(r,"109","SIMPLEMODECHANGE","SBCLICK","SBDBLCLK","SBRCLICK","SBRDBLCLK");same(o(r,"109","sb.simple","1"),"1");event(r,"109","SIMPLEMODECHANGE","");same(o(r,"109","sb.simple","1"),"1");same(r.pollEvent("0"),"");
            SwingUtilities.invokeAndWait(()->{JComponent c=r.componentForTest("1","109");for(int b:new int[]{1,3})for(int n:new int[]{1,2})for(MouseListener l:c.getMouseListeners())l.mousePressed(new MouseEvent(c,MouseEvent.MOUSE_PRESSED,0,0,10,5,n,false,b));});for(String n:new String[]{"SBCLICK","SBDBLCLK","SBRCLICK","SBRDBLCLK"})event(r,"109",n,"1"+FS+"10 5");
            sub(r,"110","KEYDOWN");SwingUtilities.invokeAndWait(()->key(r.componentForTest("1","110"),KeyEvent.VK_RIGHT,0,KeyEvent.KEY_LOCATION_STANDARD));event(r,"110","KEYDOWN","39");
            sub(r,"111","HOTITEM");SwingUtilities.invokeAndWait(()->{JComponent c=r.componentForTest("1","111");for(MouseListener l:c.getMouseListeners()){l.mouseEntered(new MouseEvent(c,MouseEvent.MOUSE_ENTERED,0,0,1,1,0,false));l.mouseExited(new MouseEvent(c,MouseEvent.MOUSE_EXITED,0,0,1,1,0,false));}});event(r,"111","HOTITEM","1");event(r,"111","HOTITEM","0");same(r.pollEvent("10"),"");
        }
        System.out.println("PASS "+checks+" v0.41.1 layer compatibility assertions");
    }
}
