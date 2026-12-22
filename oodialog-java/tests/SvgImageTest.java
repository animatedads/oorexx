package org.alchemy.oodialog;

import java.awt.image.BufferedImage;
import java.nio.charset.StandardCharsets;
import java.nio.file.*;
import java.util.*;
import java.io.*;
import javax.imageio.ImageIO;
import javax.swing.*;
import static org.alchemy.oodialog.RendererTest.*;

public final class SvgImageTest {
    static int checks;
    static void same(Object a,Object b){checks++;if(!Objects.equals(a,b))throw new AssertionError("expected "+b+" got "+a);}
    static void check(boolean a,String b){checks++;if(!a)throw new AssertionError(b);}
    static byte[] bytes(String s){return s.getBytes(StandardCharsets.UTF_8);}
    static byte[] svg(String body){return bytes("<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 32 32'>"+body+"</svg>");}
    static BufferedImage image(String body)throws IOException{return SvgImage.decode(svg(body));}
    static void rejects(byte[] b){try{SvgImage.decode(b);throw new AssertionError("accepted unsupported SVG");}catch(IOException ex){checks++;}}
    static String wire(byte[] b){return "data:image/svg+xml;base64,"+Base64.getEncoder().encodeToString(b);}
    public static void main(String[] args)throws Exception{
        BufferedImage a=image("<rect x='2' y='2' width='10' height='8' fill='#123456'/>");
        same(a.getWidth(),32);same(a.getHeight(),32);same(a.getRGB(4,4),0xff123456);same(a.getRGB(0,0),0);
        a=image("<g transform='translate(8 4) scale(2)' fill='red'><rect width='5' height='5'/></g>");
        same(a.getRGB(10,6),0xffff0000);same(a.getRGB(7,6),0);same(a.getRGB(18,6),0);
        a=image("<path fill='#00ff00' fill-rule='evenodd' d='M2 2h28v28H2z M10 10h12v12H10z'/>");
        same(a.getRGB(5,5),0xff00ff00);same(a.getRGB(16,16),0);same(a.getRGB(31,31),0);
        a=image("<path d='M4 16 A12 12 0 0116 4 a12 12 0 0 1 12 12 A12 12 0 0 1 16 28 A12 12 0 0 1 4 16z' fill='blue'/>");
        same(a.getRGB(16,16),0xff0000ff);same(a.getRGB(0,0),0);same(a.getRGB(16,6),0xff0000ff);same(a.getRGB(16,26),0xff0000ff);
        a=image("<path d='M2 16 Q8 2 16 16 T30 16' stroke='#ff0000' stroke-width='2' fill='none'/>");
        check((a.getRGB(9,9)>>>24)>0,"quadratic");check((a.getRGB(23,23)>>>24)>0,"smooth quadratic");
        a=image("<path d='M2 16 C2 2 14 2 16 16 S30 30 30 16' stroke='blue' stroke-width='2' fill='none'/>");
        check((a.getRGB(8,5)>>>24)>0,"cubic");check((a.getRGB(24,26)>>>24)>0,"smooth cubic");
        a=image("<defs><path id='x' d='M0 0h8v8z'/><style>.mark {color:#abcdef;}</style></defs><use href='#x' x='10' y='10' class='mark' fill='currentColor'/>");
        same(a.getRGB(16,12),0xffabcdef);same(a.getRGB(5,5),0);
        a=image("<defs><linearGradient id='g'><stop offset='0' stop-color='red'/><stop offset='1' stop-color='blue'/></linearGradient></defs><rect width='32' height='32' fill='url(#g)'/>");
        check(((a.getRGB(1,15)>>16)&255)>220,"gradient red");check((a.getRGB(30,15)&255)>220,"gradient blue");
        a=image("<rect width='32' height='32' fill='#00ff00' opacity='.5'/>");
        same(a.getRGB(15,15)>>>24,128);
        a=SvgImage.decode(bytes("<svg width='40' height='20' viewBox='0 0 10 10'><rect width='10' height='10' fill='red'/></svg>"));
        same(a.getWidth(),40);same(a.getHeight(),20);same(a.getRGB(0,10),0);same(a.getRGB(20,10),0xffff0000);
        rejects(bytes("<!DOCTYPE svg [<!ENTITY x SYSTEM 'file:///etc/passwd'>]><svg>&x;</svg>"));
        rejects(svg("<use href='https://example.invalid/remote.svg#x'/>"));
        rejects(svg("<g id='x'><use href='#x'/></g>"));
        rejects(svg("<script>alert(1)</script>"));
        rejects(svg("<path d='M0 0 L'/>"));
        rejects(bytes("<svg width='100000' height='100000'/>"));
        rejects(svg("<rect width='32' height='32' fill='url(https://example.invalid/a)'/>"));
        rejects(svg("<g opacity='.5'><rect width='1' height='1'/></g>"));
        Path kde=Path.of("../oodialog-wasm/src/kde");int total=0;
        try(SwingRenderer r=new SwingRenderer(true);var paths=Files.list(kde)){
            act(r,"create",spec("1"),ctl("IMAGE","101","",""));
            for(Path p:paths.filter(x->x.toString().endsWith(".svg")).sorted().toList()){
                byte[] data=Files.readAllBytes(p);BufferedImage img=SvgImage.decode(data);
                check(img.getWidth()==16||img.getWidth()==64,p+" width");same(img.getHeight(),img.getWidth());
                int[] px=img.getRGB(0,0,img.getWidth(),img.getHeight(),null,0,img.getWidth());
                check(Arrays.stream(px).anyMatch(x->(x>>>24)>0),p+" ink");check(Arrays.stream(px).anyMatch(x->(x>>>24)==0),p+" transparency");
                same(act(r,"image","kde:"+p.getFileName(),wire(data)),"1");
                same(op(r,"1","101","image","kde:"+p.getFileName()),"1");
                SwingUtilities.invokeAndWait(()->{
                    ImageIcon icon=(ImageIcon)((JLabel)r.componentForTest("1","101")).getIcon();
                    same(icon.getIconWidth(),img.getWidth());same(icon.getIconHeight(),img.getHeight());
                });
                if(args.length>0)ImageIO.write(img,"png",Path.of(args[0],p.getFileName().toString()+".png").toFile());
                total++;
            }
            same(total,20);
            // Confirm the base64 table staged by the Rexx layer is identical to the source art.
            Set<String> table=new HashSet<>();
            for(String line:Files.readAllLines(Path.of("../oodialog-wasm/dist/oodKdeIcons.txt"))){
                if(line.isBlank()||line.startsWith("#"))continue;
                String[] words=line.split("\\s+",5);if(table.add(words[3]))same(Arrays.equals(Base64.getDecoder().decode(words[4]),Files.readAllBytes(kde.resolve(words[3]))),true);
            }
            same(table.size(),20);
            SwingUtilities.invokeAndWait(()->{
                for(int kind:new int[]{JOptionPane.ERROR_MESSAGE,JOptionPane.WARNING_MESSAGE,JOptionPane.QUESTION_MESSAGE,JOptionPane.INFORMATION_MESSAGE}){
                    Icon icon=r.messageIcon(kind);check(icon!=null,"system message icon");same(icon.getIconWidth(),32);same(icon.getIconHeight(),32);
                }
                same(r.messageIcon(JOptionPane.PLAIN_MESSAGE),null);
            });
            // Registered image replacement invalidates decoded cache.
            same(act(r,"image","same",wire(svg("<rect width='32' height='32' fill='red'/>"))),"1");same(op(r,"1","101","image","same"),"1");
            same(act(r,"image","same",wire(svg("<rect width='32' height='32' fill='blue'/>"))),"1");same(op(r,"1","101","image","same"),"1");
            SwingUtilities.invokeAndWait(()->same(((BufferedImage)((ImageIcon)((JLabel)r.componentForTest("1","101")).getIcon()).getImage()).getRGB(16,16),0xff0000ff));
            Delivery.Document doc=Delivery.decode("shape.svg","image/svg+xml",HexFormat.of().formatHex(svg("<circle cx='16' cy='16' r='8' fill='red'/>")),"");
            SwingUtilities.invokeAndWait(()->{var view=Delivery.preview(doc);check(view instanceof JLabel&&((JLabel)view).getIcon()!=null,"delivery SVG preview");});
        }
        System.out.println("PASS "+checks+" SVG assertions (all "+total+" KDE assets)");
    }
}
