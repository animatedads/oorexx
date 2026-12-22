package org.alchemy.oodialog;

import javax.swing.*;
import java.awt.*;
import java.awt.image.BufferedImage;
import java.util.Objects;
import static org.alchemy.oodialog.RendererTest.*;
import static org.alchemy.oodialog.CommonControlsTest.ctl;

public final class NestedBackdropTest {
    static int checks;
    static void same(Object got,Object want){checks++;if(!Objects.equals(got,want))throw new AssertionError("expected "+want+" got "+got);}
    static String o(SwingRenderer r,String id,String op,String... a){return RendererTest.op(r,"1",id,op,a);}
    static String band(int id,int child,int width){return "{\"id\":"+id+",\"child\":"+child+",\"cx\":"+width+"}";}
    static int pixels(SwingRenderer r,JComponent c,int rgb){
        JComponent root=r.componentForTest("1","0");
        Rectangle rect=SwingUtilities.convertRectangle(c.getParent(),c.getBounds(),root);
        BufferedImage b=r.snapshotForTest("1");rect=rect.intersection(new Rectangle(0,0,b.getWidth(),b.getHeight()));int n=0;
        for(int y=rect.y;y<rect.y+rect.height;y++)for(int x=rect.x;x<rect.x+rect.width;x++)if((b.getRGB(x,y)&0xffffff)==rgb)n++;
        return n;
    }
    static void visible(SwingRenderer r,JComponent c,int color){same(pixels(r,c,color)>10,true);}
    public static void main(String[] args)throws Exception{
        String red=BackdropTest.data(0xffbd2244,0xffbd2244,0xffbd2244,0xffbd2244);
        String blue=BackdropTest.data(0xff244dc9,0xff244dc9,0xff244dc9,0xff244dc9);
        String green=BackdropTest.data(0xff1da13a,0xff1da13a,0xff1da13a,0xff1da13a);
        try(SwingRenderer r=new SwingRenderer(true)){
            SwingUtilities.invokeAndWait(()->{
                act(r,"create",spec("1"),ctl("REBAR","20","CCS_NOPARENTALIGN","0","0","200","40"),
                    ctl("EDIT","21","","0","45","60","14"),ctl("BUTTON","22","","70","45","60","14"),ctl("LIST","23","","140","45","50","30"));
                JComponent root=r.componentForTest("1","0");root.setSize(500,200);
                Rebar rb=(Rebar)r.componentForTest("1","20");rb.setSize(500,80);
                JComponent edit=r.componentForTest("1","21");
                AbstractButton button=(AbstractButton)r.componentForTest("1","22");
                JComponent list=r.componentForTest("1","23");JScrollPane scroll=(JScrollPane)list.getParent().getParent();
                boolean editOpaque=edit.isOpaque(),buttonFill=button.isContentAreaFilled(),scrollOpaque=scroll.isOpaque(),viewOpaque=list.isOpaque(),vpOpaque=scroll.getViewport().isOpaque();
                same(act(r,"image","red",red),"1");same(act(r,"image","blue",blue),"1");same(act(r,"image","green",green),"1");
                same(o(r,"21","setText","Saved text"),"1");
                same(o(r,"21","backdrop","red","TILE"),"1");visible(r,edit,0xbd2244);
                same(o(r,"20","rb.insert","-1",band(301,21,155)),"1");rb.doLayout();
                same(edit.isOpaque(),false);visible(r,edit,0xbd2244);same(((Gdi.Panel)edit.getParent()).controlBackdrops.containsKey(edit),true);
                same(((Gdi.Panel)root).controlBackdrops.containsKey(edit),false);
                same(o(r,"20","rb.insert","-1",band(302,22,155)),"1");
                same(o(r,"22","backdrop","blue","STRETCH"),"1");same(button.isContentAreaFilled(),false);visible(r,button,0x244dc9);
                same(o(r,"20","rb.insert","-1",band(303,23,155)),"1");
                same(o(r,"23","backdrop","green","TILE"),"1");
                same(scroll.isOpaque(),false);same(scroll.getViewport().isOpaque(),false);same(list.isOpaque(),false);
                scroll.doLayout();scroll.getViewport().doLayout();visible(r,scroll,0x1da13a);
                visible(r,edit,0xbd2244);visible(r,button,0x244dc9);
                same(o(r,"20","rb.move","0","1"),"1");same(rb.bands.get(1).child,21);visible(r,edit,0xbd2244);visible(r,button,0x244dc9);
                same(o(r,"20","rb.set","1","{\"cx\":170,\"text\":\"Edit\"}"),"1");visible(r,edit,0xbd2244);
                same(o(r,"21","getText"),"Saved text");
                same(o(r,"21","backdrop","green","STRETCH"),"1");visible(r,edit,0x1da13a);
                same(o(r,"21","backdrop","invalid","TILE"),"0");visible(r,edit,0x1da13a);
                same(o(r,"20","rb.show","1","0"),"1");same(edit.isVisible(),false);
                same(o(r,"20","rb.show","1","1"),"1");visible(r,edit,0x1da13a);
                button.doClick(0);
                same(o(r,"20","rb.del","1"),"1");same(edit.getParent(),root);same(edit.isVisible(),false);
                same(((Gdi.Panel)root).controlBackdrops.containsKey(edit),true);
                same(o(r,"21","show"),"1");visible(r,edit,0x1da13a);
                same(o(r,"20","rb.del","0"),"1");same(button.getParent(),root);same(button.isContentAreaFilled(),false);
                same(o(r,"20","rb.del","0"),"1");same(scroll.getParent(),root);same(scroll.isOpaque(),false);
                // Leaving all supported hosts removes decoration and restores original peer flags.
                JPanel unrelated=new JPanel();unrelated.add(edit);unrelated.add(button);unrelated.add(scroll);
                same(edit.isOpaque(),editOpaque);same(button.isContentAreaFilled(),buttonFill);
                same(scroll.isOpaque(),scrollOpaque);same(list.isOpaque(),viewOpaque);same(scroll.getViewport().isOpaque(),vpOpaque);
                same(((Gdi.Panel)root).controlBackdrops.isEmpty(),true);
                same(o(r,"21","backdrop","red","TILE"),"0");
            });
            same(r.pollEvent("0"),String.join("\u001f","1","CMD","22","0",""));
            same(r.pollEvent("0"),"");
        }
        System.out.println("PASS "+checks+" nested control backdrop assertions");
    }
}
