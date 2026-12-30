package org.alchemy.oodialog;
import javax.swing.*;
import javax.swing.text.*;
import javax.swing.border.*;
import java.awt.*;
import java.awt.event.*;
import java.util.Objects;
import static org.alchemy.oodialog.RendererTest.*;

public final class StandardControlsTest {
    static int count;
    static void same(Object got,Object expected){count++;if(!Objects.equals(got,expected))throw new AssertionError("expected ["+expected+"] got ["+got+"]");}
    static String o(SwingRenderer r,String id,String name,String...args){return op(r,"1",id,name,args);}
    static void key(SwingRenderer r,JComponent c,int vk){same(r.routeKey(new KeyEvent(c,KeyEvent.KEY_PRESSED,0,0,vk,KeyEvent.CHAR_UNDEFINED)),true);}
    public static void main(String[] args)throws Exception{
        try(SwingRenderer r=new SwingRenderer(true)){
            act(r,"create",spec("1"),ctl("EDIT","101","Original",""),ctl("EDIT","102","A\n\nBC\n","MULTILINE"),ctl("LIST","103","","SORT"),ctl("COMBO","104","","DROPDOWN"),ctl("GROUP","105","Group",""),ctl("PROGRESS","106","",""),ctl("TRACKBAR","107","",""),ctl("LISTVIEW","108","","REPORT"));
            same(o(r,"101","font","monospace","12pt","bold"),"1");
            SwingUtilities.invokeAndWait(()->{Font f=r.componentForTest("1","101").getFont();same(f.getName(),Font.MONOSPACED);same(f.getSize(),16);same(f.isBold(),true);});
            same(o(r,"105","gbAlign","RIGHT"),"1");
            same(o(r,"105","setText","Renamed"),"1");
            SwingUtilities.invokeAndWait(()->{TitledBorder b=(TitledBorder)r.componentForTest("1","105").getBorder();same(b.getTitleJustification(),TitledBorder.RIGHT);same(b.getTitle(),"Renamed");});
            same(o(r,"101","pad","1 2 3 4"),"4 1 2 3");
            same(o(r,"101","pad"),"4 1 2 3");
            same(o(r,"105","move","40","50"),"1");
            same(o(r,"101","setParent","105"),"1");same(o(r,"105","setParent","101"),"0");
            same(o(r,"101","move","10","20"),"1");
            SwingUtilities.invokeAndWait(()->{JComponent p=r.componentForTest("1","105"),c=r.componentForTest("1","101");same(c.getLocation(),new Point(50+p.getInsets().left,70+p.getInsets().top));});
            same(o(r,"102","lineOf","3"),"2");same(o(r,"102","lineStart","2"),"3");same(o(r,"102","lineLen","2"),"2");
            same(o(r,"102","lineStart","4"),"-1");same(o(r,"102","lineLen","4"),"0");
            same(msg(r,"102",0xb1,3,3),"1");same(o(r,"102","lineOf"),"2");
            same(o(r,"102","tabSize","7"),"1");
            SwingUtilities.invokeAndWait(()->same(((JTextArea)r.componentForTest("1","102")).getTabSize(),7));
            same(msg(r,"101",0xc5,4,0),"0");same(o(r,"101","setText","Longer"),"1");same(o(r,"101","getText"),"Longer");
            same(msg(r,"101",0xb1,0,6),"1");
            SwingUtilities.invokeAndWait(()->((JTextComponent)r.componentForTest("1","101")).replaceSelection("123456"));
            same(o(r,"101","getText"),"1234");same(msg(r,"101",0xc6,0,0),"1");
            same(msg(r,"101",0xcc,35,0),"0");same(msg(r,"101",0xd2,0,0),"35");
            same(msg(r,"101",0xcc,0,0),"0");same(msg(r,"101",0xd2,0,0),"0");
            same(msg(r,"101",0xc5,0,0),"0");
            same(o(r,"103","add","B"),"0");same(o(r,"103","add","A\tX"),"0");
            same(o(r,"103","optUid","1"),"1");same(o(r,"103","optUid","0"),"2");
            same(o(r,"103","insert","0","C"),"0");same(o(r,"103","optUid","2"),"1");same(o(r,"103","optUid","1"),"2");
            same(o(r,"103","optUid","0"),"3");same(o(r,"103","optUid","9"),"0");
            same(o(r,"103","tabStops","80 160"),"1");same(o(r,"103","itemText","1"),"A\tX");
            SwingUtilities.invokeAndWait(()->{JList<?> l=(JList<?>)r.componentForTest("1","103");JScrollPane p=(JScrollPane)l.getParent().getParent();p.setSize(200,100);p.doLayout();p.getViewport().doLayout();@SuppressWarnings("unchecked") JList<String> v=(JList<String>)l;JLabel label=(JLabel)v.getCellRenderer().getListCellRendererComponent(v,"A\tX",1,false,false);same(label.getText().contains("\u00a0"),true);same(label.getText().contains("\t"),false);});
            same(o(r,"103","optAt","4","4"),"0 1");
            same(msg(r,"103",0x194,250,0),"0");same(msg(r,"103",0x193,0,0),"250");
            same(msg(r,"103",0x182,0,0),"2");same(o(r,"103","optUid","0"),"2");same(msg(r,"103",0x184,0,0),"0");same(o(r,"103","optUid","0"),"0");
            same(o(r,"103","add","New"),"0");same(o(r,"103","optUid","0"),"4");
            same(o(r,"104","setText","abcdef"),"1");same(msg(r,"104",0x142,0,4<<16|1),"1");same(o(r,"104","sel"),"2 5");
            same(msg(r,"106",0x409,0,0x332211),"0");same(msg(r,"106",0x2001,0,0x665544),"0");
            SwingUtilities.invokeAndWait(()->{JComponent c=r.componentForTest("1","106");same(c.getForeground(),new Color(0x112233));same(c.getBackground(),new Color(0x445566));});
            for(int n:new int[]{0x414,0x409})same(msg(r,"107",n,0,0),"0");same(msg(r,"107",0x404,0,0),"1");
            for(int n:new int[]{0x102F,0x1027,0x102A,0x1015})same(msg(r,"108",n,0,0),"0");
            same(o(r,"102","setText","line\n".repeat(50)),"1");
            SwingUtilities.invokeAndWait(()->{JTextArea t=(JTextArea)r.componentForTest("1","102");JScrollPane p=(JScrollPane)t.getParent().getParent();p.setSize(180,100);p.doLayout();p.getViewport().doLayout();t.setSize(t.getPreferredSize());});
            same(msg(r,"102",0xb5,1,0),"65537");same(msg(r,"102",0xb7,0,0),"0");
            SwingUtilities.invokeAndWait(()->{JTextArea t=(JTextArea)r.componentForTest("1","102");same(((JViewport)t.getParent()).getViewPosition().y>0,true);});
            same(act(r,"show","1","NORMAL"),"1");
            same(o(r,"101","grandChild","1"),"1");
            SwingUtilities.invokeAndWait(()->{JComponent c=r.componentForTest("1","101");key(r,c,KeyEvent.VK_ENTER);key(r,c,KeyEvent.VK_ESCAPE);key(r,c,KeyEvent.VK_TAB);for(FocusListener f:c.getFocusListeners())f.focusLost(new FocusEvent(c,FocusEvent.FOCUS_LOST));});
            for(String k:new String[]{"enter","escape","tab","killfocus"})same(r.pollEvent("50"),"1\u001fGC\u001f101\u001f"+k+"\u001f");
            same(r.pollEvent("20"),"");same(act(r,"destroy","1"),"1");
        }
        System.out.println("PASS "+count+" standard-control assertions");
    }
}
