package org.alchemy.oodialog;
import javax.swing.*;
import java.awt.*;
import java.awt.event.*;
import java.util.*;
import static org.alchemy.oodialog.RendererTest.*;

/** Styles not honoured up to dev33: a vertical track bar's direction, lists with MULTI and with EXTSEL, a tab control with
    FOCUSNEVER (dev34; the page's test is t62_styles).
    Architecture: Tom Dyer.  Coding: Claude (Opus 5.6).  2 Jan 2027.  CPL 1.0. */
public final class StylesTest {
    static int checks;
    static void same(Object got,Object want){checks++;if(!Objects.equals(got,want))throw new AssertionError("expected ["+want+"] got ["+got+"]");}
    static void mouse(JList<?> l,int id,int row){Rectangle b=l.getCellBounds(row,row);l.dispatchEvent(new MouseEvent(l,id,System.currentTimeMillis(),InputEvent.BUTTON1_DOWN_MASK,b.x+4,b.y+b.height/2,1,false,id==MouseEvent.MOUSE_DRAGGED?0:MouseEvent.BUTTON1));}
    static void click(JList<?> l,int row){mouse(l,MouseEvent.MOUSE_PRESSED,row);mouse(l,MouseEvent.MOUSE_RELEASED,row);}
    static void key(JList<?> l,String k){Object name=l.getInputMap().get(KeyStroke.getKeyStroke(k));l.getActionMap().get(name).actionPerformed(new ActionEvent(l,ActionEvent.ACTION_PERFORMED,""));}
    static String sel(JList<?> l){return Arrays.toString(l.getSelectedIndices());}
    public static void main(String[] args)throws Exception{
        if(args.length>0){if(GraphicsEnvironment.isHeadless())System.exit(1);Toolkit.getDefaultToolkit();return;}            // is there a display?
        try(SwingRenderer r=new SwingRenderer(true)){
            act(r,"create",spec("1"),ctl("LIST","10","","MULTI NOTIFY"),ctl("LIST","11","","EXTSEL NOTIFY"),ctl("LIST","12","","MULTI EXTSEL"),ctl("LIST","13","","NOTIFY"),
                ctl("TRACKBAR","20","","VERTICAL"),ctl("TRACKBAR","21","","HORIZONTAL"),ctl("TAB","30","","FOCUSNEVER"),ctl("TAB","31","",""));
            SwingUtilities.invokeAndWait(()->{
                for(String id:new String[]{"10","11","12","13"}){JList<String> l=list(r,id);for(String s:new String[]{"one","two","three","four"})((DefaultListModel<String>)l.getModel()).addElement(s);l.setSize(100,120);l.doLayout();}
                JList<String> l=list(r,"10");
                same(l instanceof ToggleList,true);same(list(r,"11") instanceof ToggleList,false);same(list(r,"12") instanceof ToggleList,false);
                if(!GraphicsEnvironment.isHeadless()){                                // Swing's own mouse code asks for a display
                int[] heard={0};l.addListSelectionListener(e->{if(!e.getValueIsAdjusting())heard[0]++;});
                click(l,0);click(l,2);same(sel(l),"[0, 2]");same(heard[0],2);click(l,0);same(sel(l),"[2]");
                mouse(l,MouseEvent.MOUSE_PRESSED,3);mouse(l,MouseEvent.MOUSE_DRAGGED,0);mouse(l,MouseEvent.MOUSE_RELEASED,0);same(sel(l),"[2, 3]");
                key(l,"UP");key(l,"UP");same(sel(l),"[2, 3]");same(l.getLeadSelectionIndex(),1);key(l,"SPACE");same(sel(l),"[1, 2, 3]");key(l,"SPACE");same(sel(l),"[2, 3]");
                for(String id:new String[]{"11","12"}){l=list(r,id);click(l,0);click(l,2);same(sel(l),"[2]");l.addSelectionInterval(0,0);same(sel(l),"[0, 2]");}
                }
                l=list(r,"13");l.addSelectionInterval(0,0);l.addSelectionInterval(2,2);same(sel(l),"[2]");
                same(((JSlider)r.componentForTest("1","20")).getInverted(),true);same(((JSlider)r.componentForTest("1","21")).getInverted(),false);
                same(r.componentForTest("1","30").isFocusable(),false);same(r.componentForTest("1","31").isFocusable(),true);
            });
        }
        System.out.println("PASS "+checks+" style assertions ("+(GraphicsEnvironment.isHeadless()?"no display: mouse and keys not tried":"with mouse and keys")+")");
    }
    @SuppressWarnings("unchecked") static JList<String> list(SwingRenderer r,String id){return (JList<String>)(JList<?>)r.componentForTest("1",id);}
}
