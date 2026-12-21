/*
 * ooDialog Java ICO/CUR reader. Architecture: Tom Dyer, Alchemy project.
 * Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
 * Common Public License v1.0 (LICENSE).
 */
package org.alchemy.oodialog;

import javax.imageio.ImageIO;
import java.awt.image.BufferedImage;
import java.io.*;
import java.util.*;

/** Windows icon containers with PNG or uncompressed 1/4/8/24/32-bit DIB frames. */
final class IconImage {
    record Entry(int width,int height,int bits,int offset,int length){}
    static int u8(byte[] b,int p){return b[p]&255;}
    static int u16(byte[] b,int p){return u8(b,p)|(u8(b,p+1)<<8);}
    static int i32(byte[] b,int p){return u16(b,p)|(u16(b,p+2)<<16);}
    static boolean matches(byte[] b){return b.length>=6&&u16(b,0)==0&&(u16(b,2)==1||u16(b,2)==2);}
    static BufferedImage decode(byte[] b)throws IOException{
        if(!matches(b))return null;
        int count=u16(b,4);if(count==0||6L+16L*count>b.length)throw new IOException("invalid icon directory");
        List<Entry> entries=new ArrayList<>();for(int i=0;i<count;i++){
            int p=6+16*i,w=u8(b,p),h=u8(b,p+1),bits=u16(b,p+6),len=i32(b,p+8),off=i32(b,p+12);
            if(len<=0||off<6+16*count||(long)off+len>b.length)continue;
            entries.add(new Entry(w==0?256:w,h==0?256:h,bits,off,len));
        }
        entries.sort(Comparator.comparingInt((Entry e)->e.width*e.height).thenComparingInt(Entry::bits).reversed());
        for(Entry e:entries){
            BufferedImage image;
            try{image=frame(b,e);}catch(IOException|RuntimeException ex){continue;}
            if(image!=null)return image;
        }throw new IOException("no supported icon image");
    }
    static BufferedImage frame(byte[] b,Entry e)throws IOException{
        int p=e.offset,end=p+e.length;
        if(e.length>=8&&i32(b,p)==0x474e5089){
            if(e.length<24||Integer.reverseBytes(i32(b,p+16))!=e.width||Integer.reverseBytes(i32(b,p+20))!=e.height)throw new IOException("invalid PNG icon dimensions");
            BufferedImage png=ImageIO.read(new ByteArrayInputStream(b,p,e.length));
            if(png==null||png.getWidth()!=e.width||png.getHeight()!=e.height)throw new IOException("invalid PNG icon dimensions");return png;
        }
        if(e.length<40)return null;
        int hdr=i32(b,p),w=i32(b,p+4),height=i32(b,p+8),bits=u16(b,p+14);
        if(hdr<40||hdr>e.length||w!=e.width||Math.abs((long)height)!=e.height*2L||u16(b,p+12)!=1||i32(b,p+16)!=0)return null;
        if(bits!=1&&bits!=4&&bits!=8&&bits!=24&&bits!=32)return null;
        int h=e.height,colors=bits<=8?i32(b,p+32):0;if(bits<=8&&colors==0)colors=1<<bits;
        if(colors<0||colors>(bits<=8?1<<bits:0))return null;
        int xorStride=((w*bits+31)/32)*4,maskStride=((w+31)/32)*4;
        long palette=(long)p+hdr,pixels=palette+4L*colors,mask=pixels+(long)xorStride*h;
        if(mask>end||bits!=32&&mask+(long)maskStride*h>end)return null;
        boolean hasMask=mask+(long)maskStride*h<=end,hasAlpha=false;
        if(bits==32)for(int y=0;y<h&&!hasAlpha;y++)for(int x=0;x<w;x++)if(u8(b,(int)pixels+y*xorStride+x*4+3)!=0){hasAlpha=true;break;}
        BufferedImage result=new BufferedImage(w,h,BufferedImage.TYPE_INT_ARGB);
        for(int y=0;y<h;y++){
            int row=height<0?y:h-1-y,start=(int)pixels+row*xorStride,maskRow=(int)mask+row*maskStride;
            for(int x=0;x<w;x++){
                int q,alpha=255;
                if(bits>=24){q=start+x*(bits/8);if(bits==32&&hasAlpha)alpha=u8(b,q+3);}
                else {int n=bits==8?u8(b,start+x):bits==4?(u8(b,start+x/2)>>(x%2==0?4:0))&15:(u8(b,start+x/8)>>(7-x%8))&1;if(n>=colors)throw new IOException("icon palette index");q=(int)palette+n*4;}
                if(hasMask&&(!hasAlpha||bits!=32)&&(u8(b,maskRow+x/8)&(128>>(x%8)))!=0)alpha=0;
                result.setRGB(x,y,(alpha<<24)|(u8(b,q+2)<<16)|(u8(b,q+1)<<8)|u8(b,q));
            }
        }return result;
    }
    private IconImage(){}
}
