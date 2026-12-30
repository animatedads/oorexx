package org.alchemy.oodialog;
import java.awt.image.BufferedImage;
import java.io.*;
import java.nio.*;
import java.nio.file.*;
import java.util.*;
import javax.imageio.ImageIO;
import javax.swing.*;
import static org.alchemy.oodialog.RendererTest.*;

public final class IconImageTest {
    static int checks;
    static void same(Object a,Object b){checks++;if(!Objects.equals(a,b))throw new AssertionError("expected "+b+" got "+a);}
    static byte[] wrap(int w,int h,int bits,byte[] frame){
        ByteBuffer b=ByteBuffer.allocate(22+frame.length).order(ByteOrder.LITTLE_ENDIAN);
        b.putShort((short)0).putShort((short)1).putShort((short)1).put((byte)w).put((byte)h).putShort((short)0).putShort((short)1).putShort((short)bits).putInt(frame.length).putInt(22).put(frame);
        return b.array();
    }
    static byte[] dib(int bits,boolean alpha){
        int colors=bits==1?2:0,stride=((2*bits+31)/32)*4;
        ByteBuffer b=ByteBuffer.allocate(40+colors*4+stride+4).order(ByteOrder.LITTLE_ENDIAN);
        b.putInt(40).putInt(2).putInt(2).putShort((short)1).putShort((short)bits).putInt(0).putInt(stride).putInt(0).putInt(0).putInt(colors).putInt(0);
        if(bits==1){b.putInt(0x000000ff).putInt(0x00ff0000).put((byte)0x80);b.position(40+colors*4+stride);}
        else if(bits==24){b.put(new byte[]{0,0,(byte)255,(byte)255,0,0,0,0});}
        else {b.putInt(alpha?0x80ff0000:0x00ff0000).putInt(alpha?0x000000ff:0x000000ff);}
        b.put((byte)0x40);return wrap(2,1,bits,b.array());
    }
    public static void main(String[] a)throws Exception{
        for(int bits:new int[]{1,24,32}){
            BufferedImage img=IconImage.decode(dib(bits,false));same(img.getWidth(),2);same(img.getHeight(),1);same(img.getRGB(0,0),0xffff0000);same(img.getRGB(1,0),0x000000ff);
        }
        BufferedImage alpha=IconImage.decode(dib(32,true));same(alpha.getRGB(0,0),0x80ff0000);same(alpha.getRGB(1,0),0x000000ff);
        BufferedImage png=new BufferedImage(3,2,BufferedImage.TYPE_INT_ARGB);png.setRGB(1,1,0x70abcdef);ByteArrayOutputStream out=new ByteArrayOutputStream();ImageIO.write(png,"png",out);
        byte[] embedded=wrap(3,2,32,out.toByteArray());same(IconImage.decode(embedded).getRGB(1,1),0x70abcdef);
        byte[] actual=Files.readAllBytes(Path.of("../oodialog-wasm/tests/res/t36_resimage.files/app.ico"));
        BufferedImage upstream=IconImage.decode(actual);same(upstream.getWidth(),32);same(upstream.getHeight(),32);
        same(Arrays.stream(upstream.getRGB(0,0,32,32,null,0,32)).anyMatch(x->(x>>>24)>0),true);
        byte[] invalid=Arrays.copyOf(actual,30);boolean rejected=false;try{IconImage.decode(invalid);}catch(IOException e){rejected=true;}same(rejected,true);
        try(SwingRenderer r=new SwingRenderer(true)){
            act(r,"create",spec("1"),ctl("IMAGE","101","",""));
            same(act(r,"image","ico","data:image/x-icon;base64,"+Base64.getEncoder().encodeToString(actual)),"1");
            same(op(r,"1","101","image","ico"),"1");
            SwingUtilities.invokeAndWait(()->{ImageIcon icon=(ImageIcon)((JLabel)r.componentForTest("1","101")).getIcon();same(icon.getIconWidth()>0,true);same(icon.getIconHeight()>0,true);});
        }
        System.out.println("PASS "+checks+" icon image assertions");
    }
}
