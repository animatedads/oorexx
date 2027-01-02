package org.alchemy.oodialog;
import javax.swing.*;
import java.awt.*;
import java.awt.image.BufferedImage;
import java.util.*;
import java.util.List;
import static org.alchemy.oodialog.RendererTest.*;

/** What a person must be able to read: wrapped static texts and edits, whole button labels (dev29, asked for by lane
    notnotes-oodialog, REQ-00018273).  Architecture: Tom Dyer.  Coding: Claude (Opus 5.6).  1 Jan 2027.  CPL 1.0. */
public final class WrapTest {
    static int checks;
    static void same(Object got,Object want){checks++;if(!Objects.equals(got,want))throw new AssertionError("expected ["+want+"] got ["+got+"]");}
    static String box(String kind,String id,String cx,String cy,String text,String opts){return rec("kind",kind,"id",id,"x","4","y","5","cx",cx,"cy",cy,"text",text,"opts",opts);}
    /** the rows of pixels that carry ink, as the count of separate bands: the lines a person sees */
    static int bands(JComponent c){
        BufferedImage p=new BufferedImage(c.getWidth(),c.getHeight(),BufferedImage.TYPE_INT_RGB);Graphics2D g=p.createGraphics();g.setColor(Color.WHITE);g.fillRect(0,0,p.getWidth(),p.getHeight());c.setForeground(Color.BLACK);c.paint(g);g.dispose();
        int n=0;boolean in=false;for(int y=0;y<p.getHeight();y++){boolean ink=false;for(int x=0;x<p.getWidth();x++)ink|=(p.getRGB(x,y)&255)<128;if(ink&&!in)n++;in=ink;}return n;
    }
    public static void main(String[] args)throws Exception{
        String words="nnn nnn nnn nnn nnn nnn nnn nnn nnn nnn nnn nnn";                 // no ascenders or dots, so a line is one band
        try(SwingRenderer r=new SwingRenderer(true)){
            act(r,"create",spec("1"),
                box("STATIC","101","60","60",words,""),box("STATIC","102","60","60",words,"LEFTNOWRAP"),box("STATIC","103","60","60",words,"SIMPLE"),
                box("STATIC","104","60","60",words,"ENDELLIPSIS"),box("STATIC","105","60","8",words,""),box("STATIC","106","60","60","nnn\nnnn",""),
                box("STATIC","107","60","60","<html><b>nnn</b>",""),box("STATIC","108","60","60","nnn","CENTERIMAGE"),box("STATIC","109","60","60","nnn",""),
                box("EDIT","201","60","60",words,"MULTILINE"),box("EDIT","202","60","60",words,"MULTILINE AUTOSCROLLH"),box("EDIT","203","60","60",words,"MULTILINE HSCROLL"),
                box("BUTTON","301","26","14","Go",""));
            SwingUtilities.invokeAndWait(()->{
                StaticText t=(StaticText)r.componentForTest("1","101");List<String> l=t.lines(t.getWidth(),t.getHeight());FontMetrics f=t.getFontMetrics(t.getFont());
                same(l.size()>1,true);same(String.join(" ",l),words);for(String s:l)same(f.stringWidth(s)<=t.getWidth(),true);
                same(bands(t),Math.min(l.size(),t.getHeight()/f.getHeight()));
                for(String id:new String[]{"102","103","104","105"})same(bands(r.componentForTest("1",id)),1);
                same(bands(r.componentForTest("1","106")),2);
                same(((StaticText)r.componentForTest("1","107")).lines(900,60),List.of("<html><b>nnn</b>"));
                same(t.lines(1,900).size(),12);                                          // words wider than the rectangle: one on each line
                same(t.lines(900,900).size(),1);
                t.setText("");same(bands(t),0);
                JTextArea a=(JTextArea)r.componentForTest("1","201");same(a.getLineWrap(),true);same(a.getWrapStyleWord(),true);same(a.getLineCount(),1);
                for(String id:new String[]{"202","203"})same(((JTextArea)r.componentForTest("1",id)).getLineWrap(),false);
                JButton b=(JButton)r.componentForTest("1","301");Insets i=b.getInsets();
                same(b.getFontMetrics(b.getFont()).stringWidth("Go")<=b.getWidth()-i.left-i.right,true);
            });
            same(op(r,"1","201","lineLen","0"),Integer.toString(words.length()));          // the line calls still count hard lines
        }
        System.out.println("PASS "+checks+" wrapping assertions");
    }
}
