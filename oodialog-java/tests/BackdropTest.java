package org.alchemy.oodialog;
import java.awt.*;
import java.awt.image.BufferedImage;
import java.io.*;
import java.util.*;
import javax.imageio.ImageIO;
import javax.swing.*;
import static org.alchemy.oodialog.RendererTest.*;

public final class BackdropTest {
    static int checks;
    static void same(Object got,Object want){checks++;if(!Objects.equals(got,want))throw new AssertionError("expected "+want+" got "+got);}
    static String data(int... colors)throws Exception{
        BufferedImage image=new BufferedImage(2,2,BufferedImage.TYPE_INT_ARGB);image.setRGB(0,0,2,2,colors,0,2);
        ByteArrayOutputStream bytes=new ByteArrayOutputStream();ImageIO.write(image,"png",bytes);return "data:image/png;base64,"+Base64.getEncoder().encodeToString(bytes.toByteArray());
    }
    static int pixel(SwingRenderer r,int x,int y){return r.snapshotForTest("1").getRGB(x,y)&0xffffff;}
    static String o(SwingRenderer r,String id,String command,String... a){return op(r,"1",id,command,a);}
    public static void main(String[] args)throws Exception{
        String pattern=data(0xffff0000,0xff00ff00,0xff0000ff,0xffffffff);
        String blue=data(0xff2233ee,0xff2233ee,0xff2233ee,0xff2233ee);
        try(SwingRenderer r=new SwingRenderer(true)){
            SwingUtilities.invokeAndWait(()->{
                act(r,"create",spec("1"),ctl("STATIC","10","","OWNER"),ctl("STATIC","11","",""),ctl("BUTTON","12","Press",""),ctl("EDIT","13","text",""));
                var panel=r.componentForTest("1","0");panel.setSize(160,120);
                same(o(r,"10","move","10","10"),"1");same(o(r,"10","size","12","12"),"1");
                same(o(r,"11","move","16","16"),"1");same(o(r,"11","size","16","16"),"1");
                same(act(r,"image","pattern",pattern),"1");same(act(r,"image","blue",blue),"1");
                same(o(r,"10","backdrop","pattern","TILE"),"1");same(o(r,"11","backdrop","blue","STRETCH"),"1");
                same(pixel(r,10,10),0xff0000);same(pixel(r,11,10),0x00ff00);same(pixel(r,10,11),0x0000ff);same(pixel(r,12,12),0xff0000);
                same(pixel(r,21,21),0xffffff);same(pixel(r,25,25),0x2233ee); // foreground wins overlap
                same(o(r,"10","hide"),"1");same(pixel(r,21,21),0x2233ee);same(o(r,"10","show"),"1");same(pixel(r,21,21),0xffffff);
                same(o(r,"10","move","40","10"),"1");same(pixel(r,21,21),0x2233ee);same(pixel(r,40,10),0xff0000);
                same(o(r,"10","backdrop","pattern","STRETCH"),"1");same(pixel(r,42,12),0xff0000);same(pixel(r,49,12),0x00ff00);
                same(o(r,"10","size","20","20"),"1");same(pixel(r,58,28),0xffffff);
                same(o(r,"10","backdrop","missing","TILE"),"0");same(pixel(r,58,28),0xffffff);
                same(o(r,"10","backdrop","blue","TILE"),"1");same(pixel(r,58,28),0x2233ee);
                JComponent button=r.componentForTest("1","12");
                same(o(r,"12","move","10","45"),"1");same(o(r,"12","size","60","24"),"1");same(o(r,"12","backdrop","blue","STRETCH"),"1");
                same(button.getParent(),panel);same(o(r,"12","getText"),"Press");
                same(((AbstractButton)button).isContentAreaFilled(),false);
                ((AbstractButton)button).doClick(0);
                JComponent edit=r.componentForTest("1","13");
                same(o(r,"13","move","10","80"),"1");same(o(r,"13","size","80","24"),"1");
                same(o(r,"13","backdrop","blue","TILE"),"1");same(edit.isOpaque(),false);
                same(o(r,"13","setText","changed"),"1");same(o(r,"13","getText"),"changed");same(edit.getParent(),panel);
                JPanel nested=new JPanel();panel.remove(edit);nested.add(edit);same(edit.isOpaque(),true);same(o(r,"13","backdrop","blue","TILE"),"0");
            });
            same(r.pollEvent("0"),String.join("\u001f","1","CMD","12","0",""));
        }
        // dev31: a dialog's picture without options fills the client area (Claude (Opus 5.6), 1 Jan 2027)
        try(SwingRenderer r=new SwingRenderer(true)){
            SwingUtilities.invokeAndWait(()->{
                act(r,"create",spec("1"));r.componentForTest("1","0").setSize(160,120);same(act(r,"image","pattern",pattern),"1");
                for(String opts:new String[]{"","STRETCH","USERESOURCE"}){
                    same(o(r,"0","backdrop","pattern",opts),"1");
                    same(pixel(r,20,20),0xff0000);same(pixel(r,140,20),0x00ff00);same(pixel(r,20,100),0x0000ff);same(pixel(r,140,100),0xffffff);
                }
                same(o(r,"0","backdrop","pattern","TILE"),"1");same(pixel(r,20,20),0xff0000);same(pixel(r,21,20),0x00ff00);same(pixel(r,140,100),0xff0000);
                BufferedImage big=new BufferedImage(40,40,BufferedImage.TYPE_INT_RGB);big.setRGB(9,9,0x123456);
                BufferedImage small=new BufferedImage(10,10,BufferedImage.TYPE_INT_RGB);Graphics g=small.createGraphics();Gdi.Panel.paintBackdrop(g,big,true,false,10,10);g.dispose();
                same(small.getRGB(9,9)&0xffffff,0x123456);                                  // never smaller than the picture
            });
        }
        System.out.println("PASS "+checks+" control backdrop assertions");
    }
}
