package org.alchemy.oodialog;

import javax.swing.*;
import java.awt.*;
import java.awt.event.*;
import java.awt.image.BufferedImage;
import java.util.Objects;
import static org.alchemy.oodialog.RendererTest.*;
import static org.alchemy.oodialog.CommonControlsTest.ctl;

public final class RebarDragTest {
    static int checks;
    static void same(Object got,Object want){checks++;if(!Objects.equals(got,want))throw new AssertionError("expected "+want+" got "+got);}
    static String op1(SwingRenderer r,String id,String cmd,String... args){return op(r,"1",id,"rb."+cmd,args);}
    static String band(int id,int child,String style){return "{\"id\":"+id+",\"child\":"+child+",\"text\":\"Band "+id+"\",\"cx\":100,\"style\":\""+style+"\"}";}
    static void insert(SwingRenderer r,String rb,int id,int child,String style){same(op1(r,rb,"insert","-1",band(id,child,style)),"1");}
    static void mouse(JLabel grip,int type,Point p){
        int button=type==MouseEvent.MOUSE_DRAGGED?MouseEvent.NOBUTTON:MouseEvent.BUTTON1;
        int mods=type==MouseEvent.MOUSE_RELEASED?0:MouseEvent.BUTTON1_DOWN_MASK;
        grip.dispatchEvent(new MouseEvent(grip,type,System.currentTimeMillis(),mods,p.x,p.y,1,false,button));
    }
    static Point center(JComponent c){return new Point(c.getWidth()/2,c.getHeight()/2);}
    static JLabel press(Rebar rb,int source){JLabel g=rb.bands.get(source).grip;mouse(g,MouseEvent.MOUSE_PRESSED,center(g));return g;}
    static Point at(Rebar rb,JLabel grip,int target){JPanel box=rb.bands.get(target).box;return SwingUtilities.convertPoint(box,center(box),grip);}
    static void drag(Rebar rb,int source,int target){JLabel g=press(rb,source);Point p=at(rb,g,target);mouse(g,MouseEvent.MOUSE_DRAGGED,p);mouse(g,MouseEvent.MOUSE_RELEASED,p);}
    static void order(Rebar rb,int... ids){same(rb.bands.stream().map(b->b.id).toList(),java.util.Arrays.stream(ids).boxed().toList());}
    static int accentPixels(Rebar rb){
        BufferedImage out=new BufferedImage(rb.getWidth(),rb.getHeight(),BufferedImage.TYPE_INT_RGB);
        Graphics2D g=out.createGraphics();rb.paint(g);g.dispose();int n=0;
        for(int y=0;y<out.getHeight();y++)for(int x=0;x<out.getWidth();x++)if(out.getRGB(x,y)==0xfff01249)n++;
        return n;
    }
    public static void main(String[] args)throws Exception{
        UIManager.put("List.selectionBackground",new Color(0xf01249));
        try(SwingRenderer r=new SwingRenderer(true)){
            act(r,"create",spec("1"),ctl("REBAR","20","CCS_NOPARENTALIGN","0","0","180","80"),
                ctl("EDIT","21","","0","0","45","12"),ctl("EDIT","22","","0","0","45","12"),
                ctl("EDIT","23","","0","0","45","12"),ctl("EDIT","24","","0","0","45","12"),
                ctl("REBAR","30","CCS_NOPARENTALIGN FIXEDORDER","0","80","180","40"));
            for(String id:new String[]{"20","30"})same(act(r,"sub","1",id,"RELEASED"),"1");
            SwingUtilities.invokeAndWait(()->{
                Rebar rb=(Rebar)r.componentForTest("1","20");rb.setSize(400,130);
                insert(r,"20",101,21,"");insert(r,"20",102,0,"HIDDEN");insert(r,"20",103,22,"");
                insert(r,"20",104,23,"BREAK");insert(r,"20",105,24,"");
                rb.doLayout();order(rb,101,102,103,104,105);
                JComponent edit=r.componentForTest("1","21");Container parent=edit.getParent();JPanel box=rb.bands.get(0).box;
                same(op(r,"1","21","setText","unchanged"),"1");
                JLabel g=press(rb,0);Point p=at(rb,g,2);mouse(g,MouseEvent.MOUSE_DRAGGED,p);
                order(rb,101,102,103,104,105);same(accentPixels(rb)>20,true);
                mouse(g,MouseEvent.MOUSE_RELEASED,p);order(rb,103,102,101,104,105);same(accentPixels(rb),0);
                same(edit.getParent(),parent);same(rb.bands.get(2).box,box);
                same(op(r,"1","21","getText"),"unchanged");same(op1(r,"20","indexOf","101"),"2");
                same(rb.bands.get(0).box.getX(),0);same(box.getX(),100);
                drag(rb,2,0);order(rb,101,102,103,104,105);
                drag(rb,3,4);order(rb,101,102,103,105,104);
                same(rb.bands.get(3).style.contains("BREAK"),true);
                same(rb.bands.get(4).style.contains("BREAK"),false);
                same(op1(r,"20","rows"),"2");
                drag(rb,0,3);order(rb,101,102,103,105,104); // cross-row is a no-op
                g=press(rb,0);p=SwingUtilities.convertPoint(rb,new Point(-10,-10),g);
                mouse(g,MouseEvent.MOUSE_DRAGGED,p);mouse(g,MouseEvent.MOUSE_RELEASED,p);
                order(rb,101,102,103,105,104);
                g=press(rb,0);mouse(g,MouseEvent.MOUSE_RELEASED,center(g));order(rb,101,102,103,105,104);
                same(op1(r,"20","set","0","{\"style\":\"NOGRIPPER\"}"),"1");same(rb.bands.get(0).grip,null);
                same(op1(r,"20","del","0"),"1");same(edit.getParent(),r.componentForTest("1","0"));same(edit.isVisible(),false);
                Rebar fixed=(Rebar)r.componentForTest("1","30");fixed.setSize(300,70);
                insert(r,"30",201,0,"");insert(r,"30",202,0,"");fixed.doLayout();drag(fixed,0,1);order(fixed,201,202);
                same(op1(r,"30","move","0","1"),"1");order(fixed,202,201);
            });
            for(int i=0;i<6;i++)same(r.pollEvent("0"),String.join("\u001f","1","NOTIFY","20","RELEASED",""));
            same(r.pollEvent("0"),String.join("\u001f","1","NOTIFY","30","RELEASED",""));
            same(r.pollEvent("0"),"");
        }
        System.out.println("PASS "+checks+" interactive rebar drag assertions");
    }
}
