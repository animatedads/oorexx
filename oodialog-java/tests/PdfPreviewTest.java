package org.alchemy.oodialog;
import java.awt.image.BufferedImage;
import java.io.*;
import java.nio.charset.StandardCharsets;
import java.util.*;

public final class PdfPreviewTest {
    static int checks;
    static void same(Object got,Object want){checks++;if(!Objects.equals(got,want))throw new AssertionError("expected "+want+" got "+got);}
    static byte[] pdf(int pages)throws IOException{
        ByteArrayOutputStream out=new ByteArrayOutputStream();
        List<String> objects=new ArrayList<>();
        objects.add("<< /Type /Catalog /Pages 2 0 R >>");
        StringBuilder kids=new StringBuilder();for(int i=0;i<pages;i++)kids.append(3+i*2).append(" 0 R ");
        objects.add("<< /Type /Pages /Count "+pages+" /Kids ["+kids+"] >>");
        for(int i=0;i<pages;i++){
            objects.add("<< /Type /Page /Parent 2 0 R /MediaBox [0 0 100 100] /Contents "+(4+2*i)+" 0 R >>");
            String stream=(i%2==0?"1 0 0":"0 0 1")+" rg\n20 20 60 60 re f\n";
            objects.add("<< /Length "+stream.length()+" >>\nstream\n"+stream+"endstream");
        }
        List<Integer> offsets=new ArrayList<>();out.write("%PDF-1.4\n".getBytes(StandardCharsets.US_ASCII));
        for(int i=0;i<objects.size();i++){offsets.add(out.size());out.write(((i+1)+" 0 obj\n"+objects.get(i)+"\nendobj\n").getBytes(StandardCharsets.US_ASCII));}
        int xref=out.size();out.write(("xref\n0 "+(objects.size()+1)+"\n0000000000 65535 f \n").getBytes(StandardCharsets.US_ASCII));
        for(int offset:offsets)out.write(String.format(Locale.ROOT,"%010d 00000 n \n",offset).getBytes(StandardCharsets.US_ASCII));
        out.write(("trailer\n<< /Size "+(objects.size()+1)+" /Root 1 0 R >>\nstartxref\n"+xref+"\n%%EOF\n").getBytes(StandardCharsets.US_ASCII));
        return out.toByteArray();
    }
    static void reject(byte[] bytes,String executable)throws Exception{
        try{PdfPreview.render(bytes,executable);throw new AssertionError("unexpected PDF preview");}
        catch(IOException ex){checks++;}
    }
    public static void main(String[] args)throws Exception{
        byte[] bytes=pdf(2);byte[] copy=bytes.clone();
        reject(bytes,"off");reject(bytes,"");reject("NOT PDF".getBytes(StandardCharsets.US_ASCII),PdfPreview.executable());
        reject(bytes,"/no-such-oodialog-pdf-executable");same(Arrays.equals(bytes,copy),true);
        same(PdfPreview.MAX_PAGES,12);same(PdfPreview.MAX_EDGE,1400);
        System.out.println("PASS "+checks+" optional PDF preview contract assertions");
        if(args.length>0&&args[0].equals("--real")){
            checks=0;
            List<BufferedImage> pages=PdfPreview.render(bytes,PdfPreview.executable());
            same(pages.size(),2);
            for(int i=0;i<pages.size();i++){BufferedImage p=pages.get(i);same(p.getWidth(),1400);same(p.getHeight(),1400);same(p.getRGB(700,700)&0xffffff,i==0?0xff0000:0x0000ff);same(p.getRGB(5,5)&0xffffff,0xffffff);}
            same(Arrays.equals(bytes,copy),true);
            same(PdfPreview.render(pdf(13),PdfPreview.executable()).size(),12);
            reject("%PDF-1.4\ninvalid".getBytes(StandardCharsets.US_ASCII),PdfPreview.executable());
            System.out.println("PASS "+checks+" real Poppler PDF page assertions");
        }
    }
}
