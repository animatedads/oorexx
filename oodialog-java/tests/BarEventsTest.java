package org.alchemy.oodialog;

import javax.swing.*;
import java.awt.*;
import java.awt.event.*;
import java.util.Objects;
import static org.alchemy.oodialog.RendererTest.*;
import static org.alchemy.oodialog.CommonControlsTest.ctl;

public final class BarEventsTest {
    static int checks;
    static final String FS="\u001f";
    static void same(Object got,Object want){checks++;if(!Objects.equals(got,want))throw new AssertionError("expected ["+want+"] got ["+got+"]");}
    static String o(SwingRenderer r,String id,String name,String... a){return op(r,"1",id,name,a);}
    static void sub(SwingRenderer r,String id,String... names){for(String name:names)same(act(r,"sub","1",id,name),"1");}
    static void mouse(Component c,int type,int button,int count,int x,int y){
        int mods=type==MouseEvent.MOUSE_PRESSED?(button==1?MouseEvent.BUTTON1_DOWN_MASK:MouseEvent.BUTTON3_DOWN_MASK):0;
        c.dispatchEvent(new MouseEvent(c,type,System.currentTimeMillis(),mods,x,y,count,false,button));
    }
    static void click(Component c,int button,int count,int x,int y){mouse(c,MouseEvent.MOUSE_PRESSED,button,count,x,y);mouse(c,MouseEvent.MOUSE_RELEASED,button,count,x,y);mouse(c,MouseEvent.MOUSE_CLICKED,button,count,x,y);}
    static String poll(SwingRenderer r){return java.util.concurrent.CompletableFuture.supplyAsync(()->r.pollEvent("0")).join();}
    static void note(SwingRenderer r,String id,String code,String extra){same(poll(r),String.join(FS,"1","NOTIFY",id,code,extra));}
    static void coordNote(SwingRenderer r,String id,String code,int cmd){String[] a=poll(r).split(FS,-1);same(a.length,6);same(a[0],"1");same(a[1],"NOTIFY");same(a[2],id);same(a[3],code);same(a[4],""+cmd);same(a[5].matches("-?\\d+ -?\\d+"),true);}
    public static void main(String[] args)throws Exception{
        try(SwingRenderer r=new SwingRenderer(true)){
            act(r,"create",spec("1"),ctl("TOOLBAR","200","CCS_ADJUSTABLE","0","0","180","16"),
                ctl("REBAR","210","CCS_NOPARENTALIGN","0","25","180","22"),
                ctl("EDIT","211","","0","0","80","12"),ctl("MONTHCALENDAR","220","","5","55","150","90"),
                ctl("TOOLBAR","230","CCS_BOTTOM","3","4","80","15"),ctl("TOOLBAR","231","CCS_NORESIZE","4","40","80","15"));
            same(o(r,"200","tb.insert","-1",CommonControlsTest.button(301,"Alpha","BUTTON","ENABLED")),"1");
            same(o(r,"200","tb.insert","-1",CommonControlsTest.button(302,"Beta","CHECK","ENABLED")),"1");
            sub(r,"200","RELEASED","TBCLICK","TBRCLICK","TBRDBLCLK");
            sub(r,"210","NCHITTEST","RELEASED");sub(r,"220","VIEWCHANGE");
            SwingUtilities.invokeAndWait(()->{
                var panel=r.componentForTest("1","0");var tb=(CommonControls.Toolbar)r.componentForTest("1","200");
                var bottom=r.componentForTest("1","230");var fixed=r.componentForTest("1","231");var rb=(Rebar)r.componentForTest("1","210");
                same(bottom.getY()+bottom.getHeight(),panel.getHeight());same(bottom.getWidth(),panel.getWidth());same(fixed.getX()>0,true);same(fixed.getWidth()<panel.getWidth(),true);
                same(rb.getY()>0,true);
                Rectangle fixedBefore=fixed.getBounds(),rbBefore=rb.getBounds();
                o(r,"0","size","700","500");same(bottom.getY()+bottom.getHeight(),500);same(fixed.getBounds(),fixedBefore);same(rb.getBounds(),rbBefore);
                tb.doLayout();AbstractButton a=(AbstractButton)tb.getComponent(0),b=(AbstractButton)tb.getComponent(1);
                click(a,1,1,4,4);note(r,"200","RELEASED","");same(poll(r),String.join(FS,"1","CMD","301","0",""));coordNote(r,"200","TBCLICK",301);
                click(b,1,1,3,3);note(r,"200","RELEASED","");same(poll(r),String.join(FS,"1","CMD","302","0",""));coordNote(r,"200","TBCLICK",302);same(o(r,"200","tb.has","302","CHECKED"),"1");
                click(b,3,1,3,3);coordNote(r,"200","TBRCLICK",302);click(b,3,2,3,3);coordNote(r,"200","TBRDBLCLK",302);coordNote(r,"200","TBRCLICK",302);
                click(tb,1,1,tb.getWidth()-10,8);coordNote(r,"200","TBCLICK",-1);click(tb,1,2,tb.getWidth()-10,8);coordNote(r,"200","TBCLICK",-1);note(r,"200","TBCUSTOMIZE","");
                same(o(r,"200","tb.delete","2"),"0");same(o(r,"200","tb.delete","-1"),"0");same(o(r,"200","tb.delete","0"),"1");same(o(r,"200","tb.count"),"1");same(o(r,"200","tb.indexOf","302"),"0");
                same(o(r,"210","rb.insert","-1","{\"id\":7,\"child\":211,\"text\":\"Band\",\"cx\":120}"),"1");rb.doLayout();
                JLabel grip=rb.bands.get(0).grip;mouse(grip,MouseEvent.MOUSE_MOVED,0,0,1,1);coordNote(r,"210","NCHITTEST",1);
                mouse(grip,MouseEvent.MOUSE_MOVED,0,0,2,1);same(poll(r),"");
                click(grip,1,1,1,1);note(r,"210","RELEASED","");
                same(o(r,"220","mc.set","2024-02-15T00:00:00"),"1");same(o(r,"220","mc.view"),"month");same(o(r,"220","mc.view","unknown"),"0");same(poll(r),"");
                var mc=(CommonControls.Month)r.componentForTest("1","220");
                same(o(r,"220","mc.view","year"),"1");note(r,"220","VIEWCHANGE","year"+FS+"month");same(mc.grid.getComponentCount(),12);same(mc.title.getText(),"2024");
                same(o(r,"220","mc.view","year"),"1");same(poll(r),"");
                click(mc.title,1,1,1,1);note(r,"220","VIEWCHANGE","decade"+FS+"year");same(mc.title.getText(),"2020-2029");same(mc.grid.getComponentCount(),12);
                click(mc.title,1,1,1,1);note(r,"220","VIEWCHANGE","century"+FS+"decade");same(mc.title.getText(),"2000-2099");
                ((AbstractButton)mc.grid.getComponent(3)).doClick(0);note(r,"220","VIEWCHANGE","decade"+FS+"century");
                ((AbstractButton)mc.grid.getComponent(5)).doClick(0);note(r,"220","VIEWCHANGE","year"+FS+"decade");
                ((AbstractButton)mc.grid.getComponent(1)).doClick(0);note(r,"220","VIEWCHANGE","month"+FS+"year");same(mc.grid.getComponentCount(),49);
                same(o(r,"220","mc.get"),"2024-02-15T00:00:00");same(o(r,"220","mc.view"),"month");same(poll(r),"");
            });
        }
        System.out.println("PASS "+checks+" v0.42 toolbar, rebar and calendar assertions");
    }
}
