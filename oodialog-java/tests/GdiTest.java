package org.alchemy.oodialog;

import java.awt.*;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.util.Base64;
import javax.imageio.ImageIO;
import javax.swing.SwingUtilities;
import static org.alchemy.oodialog.RendererTest.*;

public final class GdiTest {
    static int checked;
    static void check(boolean ok,String name){checked++;if(!ok)throw new AssertionError(name);}
    static void same(String actual,String expected){check(actual.equals(expected),"expected "+expected+" got "+actual);}
    static String f(String... v){return String.join("\u001f",v);}
    static String style(String dash,String fill){return f("#000000","1",dash,fill,"bold 10pt \"Dialog\", sans-serif","#010203","O","#ff00ff","LEFT TOP");}
    static String call(SwingRenderer r,String id,String verb,String style,String... vals){return op(r,"1",id,"gdi",verb,f(vals),style);}
    static String px(SwingRenderer r,String id,int x,int y){return call(r,id,"getPixel","",Integer.toString(x),Integer.toString(y));}
    static String record(String key,String id,String verb,String values,String style){return String.join("\u001d",key,id,verb,values,style);}
    static int rgb(BufferedImage i,int x,int y){return i.getRGB(x,y)&0xffffff;}
    public static void main(String[] args)throws Exception{
        String red=style("NULL","#ff0000"),blue=style("NULL","#0000ff"),black=style("SOLID","");
        BufferedImage bitmap=new BufferedImage(3,3,BufferedImage.TYPE_INT_ARGB);
        bitmap.setRGB(1,1,0xff00ff00);bitmap.setRGB(2,1,0xff0000ff);bitmap.setRGB(0,0,0xffff0000);
        ByteArrayOutputStream bytes=new ByteArrayOutputStream();ImageIO.write(bitmap,"png",bytes);
        String png="data:image/png;base64,"+Base64.getEncoder().encodeToString(bytes.toByteArray());
        try(SwingRenderer r=new SwingRenderer(true)){
            SwingUtilities.invokeAndWait(()->{
                act(r,"create",spec("1"),ctl("BUTTON","10","Push",""),rec("kind","IMAGE","id","11","x","100","y","5","cx","30","cy","20"));
                same(act(r,"image","bitmap",png),"1");same(act(r,"hasImage","bitmap"),"1");
                // Registration of non-raster resources remains lazy.
                same(act(r,"image","svg","data:image/svg+xml;base64,PHN2Zy8+"),"1");
                same(act(r,"hasImage","svg"),"1");
                BufferedImage original=r.snapshotForTest("1");
                same(px(r,"0",0,0),"-1");
                same(call(r,"0","pixel","","2","2","#112233"),"1");
                same(px(r,"0",2,2),"3351057");
                check(rgb(r.snapshotForTest("1"),2,2)==rgb(original,2,2),"back not visible before publication");
                same(act(r,"gdiShow"),"1");check(rgb(r.snapshotForTest("1"),2,2)==0x112233,"published physical paint");
                same(act(r,"gdiShow"),"0");
                String batch=String.join("\u001e",
                    record("1","0","clear","",""),
                    record("gone","0","pixel",f("2","2","#ffffff"),""),
                    "bad",
                    record("1","0","fillRect",f("0","0","12","12"),red),
                    record("1","0","pixel",f("2","2","#0000ff"),""),
                    record("1","10","pixel",f("1","1","#00ff00"),""),
                    record("1","999","pixel",f("1","1","#ff0000"),""));
                same(act(r,"gdiBatch",batch),"5");same(px(r,"0",2,2),"16711680");
                same(px(r,"0",3,3),"255");same(px(r,"10",1,1),"65280");
                check(rgb(r.snapshotForTest("1"),2,2)==0x112233,"whole batch remains buffered");
                same(act(r,"gdiShow"),"2");
                check(rgb(r.snapshotForTest("1"),2,2)==0x0000ff,"batch ordering at publish");
                same(call(r,"0","clear",""),"1");same(px(r,"0",2,2),"-1");
                same(call(r,"0","line",black,"1","1","20","1"),"1");same(px(r,"0",10,1),"0");
                same(call(r,"0","rect",style("SOLID","#ff0000"),"4","4","16","16","1"),"1");
                same(px(r,"0",8,8),"255");same(px(r,"0",4,8),"0");
                same(call(r,"0","flood",blue,"8","8","#000000"),"1");same(px(r,"0",8,8),"16711680");same(px(r,"0",3,8),"-1");
                same(call(r,"0","flood",blue,"-1","8","#000000"),"0");
                same(call(r,"0","arc",style("NULL","#ff0000"),"22","22","42","42","42","32","42","32","1","COUNTERCLOCKWISE"),"1");
                same(px(r,"0",32,32),"255");
                same(call(r,"0","angleArc",black,"50","50","10","0","90","60","50"),"50 40");
                same(call(r,"0","fillRect",style("NULL","hatch:CROSS:#00ff00"),"64","0","80","16"),"1");
                same(px(r,"0",68,2),"65280");same(px(r,"0",66,2),"-1");
                String[] extent=call(r,"0","extent",red,"Test").split(" ");
                check(Integer.parseInt(extent[0])>0&&Integer.parseInt(extent[1])>0,"font extent");
                same(call(r,"0","text",red,"80","0","  Test"),"1");
                same(px(r,"0",81,1),"16711935");
                same(call(r,"0","image","","bitmap","100","2","1","1","2","1"),"1");
                same(px(r,"0",100,2),"65280");same(px(r,"0",101,2),"16711680");
                same(call(r,"0","image","","missing","0","0","0","0","0","0"),"0");
                same(call(r,"0","scroll","","3","0","99","0","110","10"),"1");
                same(px(r,"0",100,2),"-1");same(px(r,"0",103,2),"65280");
                same(call(r,"0","clear","","103","2","104","3"),"1");same(px(r,"0",103,2),"-1");
                same(px(r,"0",-1,0),"-1");same(call(r,"0","size",""),original.getWidth()+" "+original.getHeight());
                same(op(r,"1","10","bitmap","bitmap",f("","bitmap","bitmap"),"FRAME"),"1");
                same(op(r,"1","10","bitmapPos","0","0"),"1");
                same(op(r,"1","10","getText"),"Push");
                same(call(r,"10","ownerDraw",""),"1");same(op(r,"1","10","setText","New"),"1");
                same(op(r,"1","10","getText"),"New");
                same(op(r,"1","11","image","bitmap","STRETCH"),"1");
                same(op(r,"1","0","backdrop","bitmap","TILE"),"1");
                same(act(r,"gdiShow"),"1");
                same(call(r,"0","clear",""),"1");same(act(r,"gdiShow"),"1");
                check(rgb(r.snapshotForTest("1"),3,3)==0xff0000,"actual tiled backdrop");
                same(op(r,"1","0","size","100","80"),"1");same(call(r,"0","size",""),"100 80");same(px(r,"0",0,0),"-1");
                same(call(r,"0","pixel","","2","2","#abcdef"),"1");
            });
            // The 250ms guard publishes an unfinished paint even without gdiShow.
            long until=System.nanoTime()+2_000_000_000L;
            boolean shown=false;
            while(System.nanoTime()<until&&!shown){Thread.sleep(40);shown=rgb(r.snapshotForTest("1"),2,2)==0xabcdef;}
            check(shown,"timer published actual pixels");same(act(r,"gdiShow"),"0");
            SwingUtilities.invokeAndWait(()->{
                same(call(r,"0","pixel","","2","2","#ffffff"),"1");
                same(act(r,"destroy","1"),"1");
                same(act(r,"gdiShow"),"0");
                same(act(r,"gdiBatch",record("1","0","pixel",f("2","2","#000000"),"")),"0");
            });
        }
        System.out.println("PASS "+checked+" GDI rendering assertions");
    }
}
