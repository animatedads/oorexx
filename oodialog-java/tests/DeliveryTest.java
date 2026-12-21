package org.alchemy.oodialog;

import javax.swing.*;
import javax.imageio.ImageIO;
import java.awt.image.BufferedImage;
import java.io.*;
import java.nio.charset.StandardCharsets;
import java.nio.file.*;
import java.util.*;
import static org.alchemy.oodialog.RendererTest.*;

public final class DeliveryTest {
    static int checks;
    static void same(Object got,Object expected){checks++;if(!Objects.equals(got,expected))throw new AssertionError("expected "+expected+" got "+got);}
    static String hex(byte[] b){return HexFormat.of().formatHex(b);}
    public static void main(String[] args)throws Exception{
        Path dir=Files.createTempDirectory("ood-deliver-test-");
        try(SwingRenderer r=new SwingRenderer(true)){
            byte[] pdf="%PDF-1.4\n%\u00ff\n%%EOF\n".getBytes(StandardCharsets.ISO_8859_1);
            same(act(r,"deliver","../parts.pdf","application/pdf",hex(pdf),"Parts in stock"),Integer.toString(pdf.length));
            Delivery.Document d=r.deliveryForTest();
            same(d.name(),"parts.pdf");same(d.title(),"Parts in stock");same(d.mime(),"application/pdf");same(d.magic(),"%PDF-");
            same(Arrays.equals(d.bytes(),pdf),true);same(d.extension(),".pdf");
            Path saved=dir.resolve("saved.pdf");d.save(saved,false);same(Arrays.equals(Files.readAllBytes(saved),pdf),true);
            try{d.save(saved,false);throw new AssertionError("overwrote without consent");}catch(FileAlreadyExistsException expected){checks++;}
            same(act(r,"deliver","bad.pdf","application/pdf","0x",""),"-1");
            same(act(r,"deliver","bad.pdf","application/pdf","a",""),"-1");
            same(r.deliveryForTest(),d);
            byte[] text="<html>literal</html>\nUnicode café 😊\n".getBytes(StandardCharsets.UTF_8);
            same(act(r,"deliver","C:\\folder\\note.txt","text/plain",hex(text),""),Integer.toString(text.length));
            Delivery.Document note=r.deliveryForTest();
            same(note.name(),"note.txt");same(note.title(),"note.txt");same(note.extension(),".txt");
            same(Arrays.equals(note.bytes(),text),true);
            SwingUtilities.invokeAndWait(()->{JTextArea view=(JTextArea)Delivery.preview(note);same(view.getText(),new String(text,StandardCharsets.UTF_8));same(view.isEditable(),false);same(view.getCaretPosition(),0);});
            note.save(saved,true);same(Arrays.equals(Files.readAllBytes(saved),text),true);
            BufferedImage image=new BufferedImage(3,2,BufferedImage.TYPE_INT_ARGB);
            image.setRGB(1,0,0xffcc2266);ByteArrayOutputStream bytes=new ByteArrayOutputStream();ImageIO.write(image,"png",bytes);
            same(act(r,"deliver","picture.png","image/png",hex(bytes.toByteArray()),"Picture"),Integer.toString(bytes.size()));
            Delivery.Document pic=r.deliveryForTest();same(pic.extension(),".png");
            SwingUtilities.invokeAndWait(()->{
                ImageIcon icon=(ImageIcon)((JLabel)Delivery.preview(pic)).getIcon();same(icon.getIconWidth(),3);same(icon.getIconHeight(),2);
                same(((BufferedImage)icon.getImage()).getRGB(1,0),0xffcc2266);
                same(Delivery.preview(d).getName(),"delivery-unavailable");
            });
            same(act(r,"deliver","..","application/octet-stream","",""),"0");
            same(r.deliveryForTest().name(),"file");same(r.deliveryForTest().title(),"file");same(r.deliveryForTest().extension(),".bin");
            same(r.deliveryForTest().bytes().length,0);same(r.deliveryForTest().magic(),"");
            same(Delivery.decode("some.exe","text/html","", "").extension(),".txt");
            same(Delivery.decode("bad\u0000name","application/octet-stream","", "").name(),"bad_name");
            same(r.pollEvent("0"),"");
            r.close();same(r.deliveryForTest(),null);
        }finally{Files.deleteIfExists(dir.resolve("saved.pdf"));Files.deleteIfExists(dir);}
        System.out.println("PASS "+checks+" document delivery assertions");
    }
}
