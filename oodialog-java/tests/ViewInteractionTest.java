package org.alchemy.oodialog;

import javax.swing.*;
import java.awt.*;
import java.awt.event.*;
import java.util.*;
import java.util.List;
import static org.alchemy.oodialog.RendererTest.*;

public final class ViewInteractionTest {
    static final String FS="\u001f";
    static int checks;
    static void same(Object got,Object want){
        checks++;if(!Objects.equals(got,want))throw new AssertionError("expected ["+want+"] got ["+got+"]");
    }
    static String o(SwingRenderer r,String id,String name,String... args){return op(r,"1",id,name,args);}
    static void sub(SwingRenderer r,String id,String... codes){for(String code:codes)same(act(r,"sub","1",id,code),"1");}
    static void event(SwingRenderer r,String id,String kind,String code,String detail){same(r.pollEvent("1000"),"1"+FS+kind+FS+id+FS+code+FS+detail);}
    static JTextField field(JComponent c){for(Component p:c.getComponents())if(p instanceof JTextField f&&f.getClientProperty("oodialog.labelEditor")!=null)return f;return null;}
    static void layout(JComponent c,int width,int height){
        JScrollPane pane=(JScrollPane)c.getParent().getParent();
        pane.setSize(width,height);pane.doLayout();pane.getViewport().doLayout();
    }
    static void key(SwingRenderer r,JComponent c,int key){
        KeyEvent e=new KeyEvent(c,KeyEvent.KEY_PRESSED,System.currentTimeMillis(),0,key,KeyEvent.CHAR_UNDEFINED);
        same(r.routeKey(e),true);
    }
    static String color(Color c){return String.format("#%06x",c.getRGB()&0xffffff);}
    public static void main(String[] args)throws Exception{
        try(SwingRenderer r=new SwingRenderer(true)){
            act(r,"create",spec("1"),ctl("LISTVIEW","201","","REPORT EDIT"),ctl("TREEVIEW","202","","EDIT"),ctl("BUTTON","1","OK","DEFAULT"));
            sub(r,"201","BEGINEDIT","ENDEDIT");sub(r,"202","BEGINEDIT","ENDEDIT");
            same(o(r,"201","lv.insCol","-1","Name"+FS+"120"+FS+"left"),"0");
            same(o(r,"201","lv.insCol","-1","Value"+FS+"100"+FS+"left"),"1");
            same(o(r,"201","lv.insRow","-1","Alpha"+FS+"A","U"),"0 1");
            same(o(r,"201","lv.insRow","-1","Beta"+FS+"B","U"),"1 2");
            SwingUtilities.invokeAndWait(()->layout(r.componentForTest("1","201"),280,120));
            same(msg(r,"201",0x1017,0,0),"1");event(r,"201","NOTIFY","BEGINEDIT","0");
            SwingUtilities.invokeAndWait(()->{JComponent c=r.componentForTest("1","201");JTextField f=field(c);same(f.getText(),"Alpha");same(f.getSelectedText(),"Alpha");f.setText("New α");key(r,f,KeyEvent.VK_ENTER);same(field(c),null);});
            event(r,"201","NOTIFY","ENDEDIT","0"+FS+"1"+FS+"New α");
            same(o(r,"201","lv.cell","0","0"),"Alpha"); // no speculative model mutation
            same(o(r,"201","lv.setCell","0","0","New α"),"1");
            same(o(r,"201","lv.cell","0","0"),"New α");
            same(msg(r,"201",0x1076,1,0),"1");event(r,"201","NOTIFY","BEGINEDIT","1");
            same(o(r,"201","editCancel"),"1");same(r.pollEvent("70"),"");
            SwingUtilities.invokeAndWait(()->same(field(r.componentForTest("1","201")),null));
            same(msg(r,"201",0x1076,1,0),"1");event(r,"201","NOTIFY","BEGINEDIT","1");
            SwingUtilities.invokeAndWait(()->{JTextField f=field(r.componentForTest("1","201"));f.setText("Rejected");key(r,f,KeyEvent.VK_ESCAPE);});
            event(r,"201","NOTIFY","ENDEDIT","1"+FS+"0"+FS);same(o(r,"201","lv.cell","1","0"),"Beta");
            same(msg(r,"201",0x1017,7,0),"0");
            same(o(r,"201","lv.view","ICON"),"1");SwingUtilities.invokeAndWait(()->layout(r.componentForTest("1","201"),280,120));
            same(msg(r,"201",0x1017,1,0),"1");event(r,"201","NOTIFY","BEGINEDIT","1");
            same(o(r,"201","lv.order","2 1"),"1"); // editing remains attached to the stable row, not old index
            SwingUtilities.invokeAndWait(()->field(r.componentForTest("1","201")).setText("Moved"));
            same(msg(r,"201",0x1017,-1,0),"0");event(r,"201","NOTIFY","ENDEDIT","0"+FS+"1"+FS+"Moved");
            same(o(r,"201","lv.cell","0","0"),"Beta");
            same(msg(r,"201",0x1017,0,0),"1");event(r,"201","NOTIFY","BEGINEDIT","0");
            same(o(r,"201","lv.del","0"),"1");same(r.pollEvent("70"),"");SwingUtilities.invokeAndWait(()->same(field(r.componentForTest("1","201")),null));
            same(o(r,"201","lv.view","REPORT"),"1");
            same(o(r,"201","lv.state","0","FOCUS"),"1");
            SwingUtilities.invokeAndWait(()->{
                JTable table=(JTable)r.componentForTest("1","201");
                KeyEvent f2=new KeyEvent(table,KeyEvent.KEY_PRESSED,System.currentTimeMillis(),0,KeyEvent.VK_F2,KeyEvent.CHAR_UNDEFINED);
                for(KeyListener l:table.getKeyListeners())l.keyPressed(f2);
                same(f2.isConsumed(),true);same(field(table).getText(),"New α");
            });
            event(r,"201","NOTIFY","BEGINEDIT","0");
            SwingUtilities.invokeAndWait(()->{
                JTextField f=field(r.componentForTest("1","201"));f.setText("Focus loss");
                for(FocusListener l:f.getFocusListeners())l.focusLost(new FocusEvent(f,FocusEvent.FOCUS_LOST,false));
            });
            event(r,"201","NOTIFY","ENDEDIT","0"+FS+"1"+FS+"Focus loss");
            same(o(r,"201","lv.cell","0","0"),"New α");
            same(o(r,"201","lv.insRow","-1","Third"+FS+"C","U"),"1 3");
            SwingUtilities.invokeAndWait(()->layout(r.componentForTest("1","201"),280,120));
            same(o(r,"201","cd.on"),"1");event(r,"201","CD","ROWS","0 1");
            // A second mutation requests another drawing but must not send while the first is outstanding.
            same(o(r,"201","lv.setCell","1","1","Changed"),"1");same(r.pollEvent("80"),"");
            same(o(r,"201","cd.paint","[[1,[[-1,\"#112233\",\"#445566\",\"bold 14pt \\\"Dialog\\\", sans-serif\"],[1,\"#abcdef\",\"\",\"\"]]]]"),"1");
            event(r,"201","CD","ROWS","0 1");same(o(r,"201","cd.paint","[]"),"1");
            SwingUtilities.invokeAndWait(()->{
                JTable t=(JTable)r.componentForTest("1","201");JLabel a=(JLabel)t.prepareRenderer(t.getCellRenderer(0,0),0,0);
                same(color(a.getForeground()),"#112233");same(color(a.getBackground()),"#445566");same(a.getFont().isBold(),true);same(a.getFont().getSize(),19);
                JLabel b=(JLabel)t.prepareRenderer(t.getCellRenderer(0,1),0,1);same(color(b.getForeground()),"#abcdef");same(b.getBackground(),t.getBackground());same(b.getFont(),t.getFont());
            });
            same(o(r,"201","lv.order","3 1"),"1");event(r,"201","CD","ROWS","0 1");same(o(r,"201","cd.paint","[]"),"1");
            SwingUtilities.invokeAndWait(()->{
                JTable t=(JTable)r.componentForTest("1","201");JLabel a=(JLabel)t.prepareRenderer(t.getCellRenderer(1,0),1,0);same(color(a.getForeground()),"#112233");
                JLabel b=(JLabel)t.prepareRenderer(t.getCellRenderer(0,0),0,0);same(b.getForeground(),t.getForeground());
            });
            same(o(r,"202","tv.ins","0","LAST","Root"+FS+"EXPANDED"),"1");
            same(o(r,"202","tv.ins","1","LAST","Child"),"2");
            SwingUtilities.invokeAndWait(()->layout(r.componentForTest("1","202"),280,120));
            same(msg(r,"202",0x110e,0,2),"1");event(r,"202","NOTIFY","BEGINEDIT","2");
            SwingUtilities.invokeAndWait(()->field(r.componentForTest("1","202")).setText("New child"));
            same(msg(r,"202",0x1116,0,0),"1");event(r,"202","NOTIFY","ENDEDIT","2"+FS+"1"+FS+"New child");
            same(o(r,"202","tv.text","2"),"Child");
            same(msg(r,"202",0x1141,0,1),"1");event(r,"202","NOTIFY","BEGINEDIT","1");
            same(msg(r,"202",0x1116,1,0),"1");event(r,"202","NOTIFY","ENDEDIT","1"+FS+"0"+FS);
            same(msg(r,"202",0x1116,0,0),"0");
            same(o(r,"202","cd.on"),"1");event(r,"202","CD","ROWS","1:0 2:1");
            same(o(r,"202","cd.paint","[[2,\"#123456\",\"#abcdef\",\"italic 12pt \\\"Dialog\\\", sans-serif\"]]"),"1");
            SwingUtilities.invokeAndWait(()->{
                JTree t=(JTree)r.componentForTest("1","202");Object child=t.getPathForRow(1).getLastPathComponent();
                JLabel label=(JLabel)t.getCellRenderer().getTreeCellRendererComponent(t,child,false,false,true,1,false);
                same(color(label.getForeground()),"#123456");same(label.getFont().isItalic(),true);
                same(color(((javax.swing.tree.DefaultTreeCellRenderer)label).getBackgroundNonSelectionColor()),"#abcdef");
            });
            same(o(r,"202","tv.expand","1","COLLAPSE"),"1");event(r,"202","CD","ROWS","1:0");same(o(r,"202","cd.paint","[]"),"1");
            same(msg(r,"202",0x110e,0,2),"0");
            // Destruction with outstanding timers and a live edit must not leak events.
            same(msg(r,"202",0x110e,0,1),"1");event(r,"202","NOTIFY","BEGINEDIT","1");
            same(act(r,"destroy","1"),"1");same(r.pollEvent("200"),"");
        }
        List<String> notices=new ArrayList<>();
        ViewInteraction.Scroll[] scroll=new ViewInteraction.Scroll[1];
        SwingUtilities.invokeAndWait(()->{
            Views.Notice note=(code,detail)->notices.add(code+":"+detail);
            JPanel host=new JPanel(null);host.setPreferredSize(new Dimension(300,300));
            JScrollPane pane=new JScrollPane(host);pane.setSize(100,100);pane.doLayout();pane.getViewport().doLayout();
            ViewInteraction.Editor ed=new ViewInteraction.Editor(note);
            ViewInteraction.Drag drag=new ViewInteraction.Drag(host,pane,note,p->7,ed);
            long now=System.currentTimeMillis();
            drag.mousePressed(new MouseEvent(host,MouseEvent.MOUSE_PRESSED,now,InputEvent.BUTTON1_DOWN_MASK,10,10,1,false,MouseEvent.BUTTON1));
            drag.mouseDragged(new MouseEvent(host,MouseEvent.MOUSE_DRAGGED,now,InputEvent.BUTTON1_DOWN_MASK,13,13,0,false,MouseEvent.NOBUTTON));
            same(notices.size(),0);
            drag.mouseDragged(new MouseEvent(host,MouseEvent.MOUSE_DRAGGED,now,InputEvent.BUTTON1_DOWN_MASK,14,10,0,false,MouseEvent.NOBUTTON));
            drag.mouseDragged(new MouseEvent(host,MouseEvent.MOUSE_DRAGGED,now,InputEvent.BUTTON1_DOWN_MASK,20,20,0,false,MouseEvent.NOBUTTON));
            same(notices.size(),1);same(notices.get(0),"BEGINDRAG:7"+FS+"11 11");
            drag.mouseReleased(new MouseEvent(host,MouseEvent.MOUSE_RELEASED,now,0,20,20,1,false,MouseEvent.BUTTON1));
            drag.mousePressed(new MouseEvent(host,MouseEvent.MOUSE_PRESSED,now,InputEvent.BUTTON3_DOWN_MASK,10,10,1,false,MouseEvent.BUTTON3));
            drag.mouseDragged(new MouseEvent(host,MouseEvent.MOUSE_DRAGGED,now,InputEvent.BUTTON3_DOWN_MASK,10,14,0,false,MouseEvent.NOBUTTON));
            same(notices.get(1),"BEGINRDRAG:7"+FS+"11 11");
            scroll[0]=new ViewInteraction.Scroll(pane,note);
            pane.getViewport().setViewPosition(new Point(0,20));pane.getViewport().setViewPosition(new Point(5,30));
            same(notices.get(2),"BEGINSCROLL:0"+FS+"20");same(notices.size(),3);
        });
        Thread.sleep(250);
        SwingUtilities.invokeAndWait(()->{same(notices.get(3),"ENDSCROLL:5"+FS+"10");scroll[0].dispose();});
        System.out.println("PASS "+checks+" view editing/custom-draw/drag/scroll assertions");
    }
}
