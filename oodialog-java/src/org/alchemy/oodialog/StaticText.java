package org.alchemy.oodialog;
import javax.swing.*;
import javax.swing.plaf.basic.BasicGraphicsUtils;
import java.awt.*;
import java.util.*;
import java.util.List;

/** A static text as Windows draws one: wrapped at words in its rectangle, from the top, cut at the edge without dots (dev29).
    One line only for SIMPLE, LEFTNOWRAP and CENTERIMAGE, and where the rectangle is not two lines high (the page's rule);
    dots only for the ellipsis styles. Hard line breaks count, but not for the ellipsis styles and CENTERIMAGE.
    It stays a JLabel, so pictures, fonts and colours work as before.
    Architecture: Tom Dyer.  Coding: Claude (Opus 5.6).  1 Jan 2027.  CPL 1.0. */
final class StaticText extends JLabel {
    private final boolean nowrap,single,dots;
    StaticText(String text,String opts){
        super(text);putClientProperty("html.disable",true);
        Set<String> o=new HashSet<>(Arrays.asList(opts.toUpperCase(Locale.ROOT).split("\\s+")));
        dots=o.contains("ENDELLIPSIS")||o.contains("PATHELLIPSIS")||o.contains("WORDELLIPSIS");
        single=dots||o.contains("CENTERIMAGE");
        nowrap=single||o.contains("SIMPLE")||o.contains("LEFTNOWRAP")||o.contains("LEFTNOWORDWRAP");
        if(o.contains("CENTER"))setHorizontalAlignment(SwingConstants.CENTER);else if(o.contains("RIGHT"))setHorizontalAlignment(SwingConstants.RIGHT);
    }
    /** the lines shown in a rectangle of this size */
    List<String> lines(int width,int height){
        FontMetrics f=getFontMetrics(getFont());String text=Objects.toString(getText(),"").replace("\r\n","\n").replace('\r','\n').replace("\t","        ");
        List<String> out=new ArrayList<>();
        if(single){out.add(text.replace('\n',' '));return out;}
        boolean wrap=!nowrap&&height>=2*f.getHeight();
        for(String hard:text.split("\n",-1)){
            if(!wrap||f.stringWidth(hard)<=width){out.add(hard);continue;}
            String line="";                                       // a word wider than the rectangle keeps its own line and is cut
            for(String word:hard.split("(?<=\\s)(?=\\S)")){
                if(!line.isBlank()&&f.stringWidth((line+word).stripTrailing())>width){out.add(line.stripTrailing());line="";}
                line+=word;
            }
            out.add(line.stripTrailing());
        }
        return out;
    }
    @Override protected void paintComponent(Graphics g0){
        if(getIcon()!=null){super.paintComponent(g0);return;}
        Graphics2D g=(Graphics2D)g0.create();
        try{
            if(isOpaque()){g.setColor(getBackground());g.fillRect(0,0,getWidth(),getHeight());}
            Insets in=getInsets();int w=getWidth()-in.left-in.right,h=getHeight()-in.top-in.bottom;if(w<=0||h<=0)return;
            g.clipRect(in.left,in.top,w,h);g.setFont(getFont());FontMetrics f=getFontMetrics(getFont());
            Color off=UIManager.getColor("Label.disabledForeground");g.setColor(isEnabled()||off==null?getForeground():off);
            List<String> lines=lines(w,h);
            // from the top; in the middle for CENTERIMAGE, and where the font is higher than the rectangle
            int y=in.top+(single||lines.size()==1&&f.getHeight()>h?(h-f.getHeight())/2:0)+f.getAscent();
            for(String line:lines){
                if(dots&&f.stringWidth(line)>w){int n=line.length();while(n>0&&f.stringWidth(line.substring(0,n)+"...")>w)n=line.offsetByCodePoints(n,-1);line=line.substring(0,n)+"...";}
                int gap=w-f.stringWidth(line),x=getHorizontalAlignment()==CENTER?gap/2:getHorizontalAlignment()==RIGHT?gap:0;
                BasicGraphicsUtils.drawString(this,g,line,in.left+x,y);y+=f.getHeight();
            }
        }finally{g.dispose();}
    }
}
