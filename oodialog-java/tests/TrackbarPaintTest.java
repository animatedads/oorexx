package org.alchemy.oodialog;

import javax.swing.*;
import java.awt.*;
import java.awt.image.BufferedImage;
import static org.alchemy.oodialog.RendererTest.*;

public final class TrackbarPaintTest {
    static int checks;
    static final Color TICKS=new Color(211,13,47),SELECT=new Color(12,177,65);
    static void check(boolean ok,String why){checks++;if(!ok)throw new AssertionError(why);}
    static void same(String a,String b){check(a.equals(b),"expected "+b+" got "+a);}
    static BufferedImage image(SwingRenderer r,String id,int w,int h){
        BufferedImage[] out=new BufferedImage[1];
        try{SwingUtilities.invokeAndWait(()->{JComponent c=r.componentForTest("1",id);c.setSize(w,h);c.doLayout();});
        SwingUtilities.invokeAndWait(()->{
            JComponent c=r.componentForTest("1",id);
            BufferedImage b=new BufferedImage(w,h,BufferedImage.TYPE_INT_RGB);Graphics2D g=b.createGraphics();
            c.paint(g);g.dispose();out[0]=b;
        });}catch(Exception e){throw new AssertionError(e);}
        return out[0];
    }
    static int pixels(BufferedImage b,Color color,int x1,int y1,int x2,int y2){
        int n=0;for(int y=y1;y<y2;y++)for(int x=x1;x<x2;x++)if(b.getRGB(x,y)==color.getRGB())n++;return n;
    }
    public static void main(String[] args){
        UIManager.put("Slider.foreground",TICKS);UIManager.put("List.selectionBackground",SELECT);
        try(SwingRenderer r=new SwingRenderer(true)){
            act(r,"create",spec("1"),ctl("TRACKBAR","10","","ENABLESELRANGE BOTH"),ctl("TRACKBAR","11","","VERTICAL ENABLESELRANGE BOTH"),
                ctl("TRACKBAR","12","","NOTICKS"),ctl("TRACKBAR","13","","AUTOTICKS"),ctl("TRACKBAR","14","","TOP"),ctl("TRACKBAR","15","","VERTICAL LEFT"));
            for(String id:new String[]{"10","11","12","14","15"}){
                boolean vertical=id.equals("11")||id.equals("15");int w=vertical?80:300,h=vertical?300:80;
                same(msg(r,id,0x404,0,31),"1");same(msg(r,id,0x404,0,67),"1");
                same(msg(r,id,0x403,0,0),"31");same(msg(r,id,0x403,1,0),"67");
                same(msg(r,id,0x410,0,0),id.equals("12")?"0":"4");           // dev35, TBM_GETNUMTICS: zero with TBS_NOTICKS (was 4)
                same(msg(r,id,0x404,0,101),"0");
                BufferedImage b=image(r,id,w,h);
                int n=pixels(b,TICKS,0,0,w,h);
                check(id.equals("12")?n==0:n>10,"explicit ticks "+id+": "+n);
                if(id.equals("10")||id.equals("11")){
                    check((vertical?pixels(b,TICKS,0,0,w/2,h):pixels(b,TICKS,0,0,w,h/2))>0,"first side");
                    check((vertical?pixels(b,TICKS,w/2,0,w,h):pixels(b,TICKS,0,h/2,w,h))>0,"second side "+id);
                    same(msg(r,id,0x40A,0,75<<16|25),"0");
                    same(msg(r,id,0x411,0,0),"25");same(msg(r,id,0x412,0,0),"75");
                    b=image(r,id,w,h);check(pixels(b,SELECT,0,0,w,h)>40,"selection painted");
                    same(msg(r,id,0x413,0,0),"0");
                    check(pixels(image(r,id,w,h),SELECT,0,0,w,h)==0,"selection cleared");
                }
                int before=pixels(image(r,id,w,h),TICKS,0,0,w,h);
                same(msg(r,id,0x409,0,0),"0");same(msg(r,id,0x410,0,0),id.equals("12")?"0":"2");
                n=pixels(image(r,id,w,h),TICKS,0,0,w,h);check(id.equals("12")?n==0:n>0&&n*2==before,"ticks cleared "+id+": "+n+" of "+before);   // dev35, TBM_CLEARTICS: the first and last stay (nothing was drawn)
                same(msg(r,id,0x414,25,0),"0");same(msg(r,id,0x410,0,0),id.equals("12")?"0":"2");    // dev35, TBM_SETTICFREQ: of use only with TBS_AUTOTICKS (was 5)
                check(pixels(image(r,id,w,h),TICKS,0,0,w,h)==n,"frequency without AUTOTICKS changes nothing "+id);
            }
            check(pixels(image(r,"13",300,80),TICKS,0,0,300,80)>100,"automatic ticks");
            // dev35: the count includes the ends and TBM_GETTIC leaves them out; held together, so that they cannot drift apart
            same(msg(r,"13",0x410,0,0),"101");same(msg(r,"13",0x403,0,0),"1");same(msg(r,"13",0x403,98,0),"99");same(msg(r,"13",0x403,99,0),"-1");
            for(int f:new int[]{25,30,7,100,1})for(int own=0;own<3;own++){
                same(msg(r,"13",0x409,0,0),"0");same(msg(r,"13",0x410,0,0),"2");same(msg(r,"13",0x403,0,0),"-1");same(msg(r,"13",0x414,f,0),"0");
                java.util.List<Integer> want=new java.util.ArrayList<>();for(int v=f;v<100;v+=f)want.add(v);
                if(own>0){same(msg(r,"13",0x404,0,33),"1");want.add(33);}if(own>1){same(msg(r,"13",0x404,0,80),"1");want.add(80);}
                java.util.Collections.sort(want);same(msg(r,"13",0x410,0,0),Integer.toString(want.size()+2));
                for(int i=0;i<want.size();i++)same(msg(r,"13",0x403,i,0),Integer.toString(want.get(i)));same(msg(r,"13",0x403,want.size(),0),"-1");
            }
            same(msg(r,"13",0x409,0,0),"0");same(msg(r,"13",0x414,1,0),"0");
            same(msg(r,"13",0x408,0,Integer.MAX_VALUE),"0");
            check(pixels(image(r,"13",300,80),TICKS,0,0,300,80)>100,"huge range bounded painting");
            same(r.pollEvent("0"),"");
        }
        System.out.println("PASS "+checks+" trackbar rendering assertions");
    }
}
