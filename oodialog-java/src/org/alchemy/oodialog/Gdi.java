/*
 * ooDialog Java2D renderer. Architecture: Tom Dyer, Alchemy project.
 * Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
 * Common Public License v1.0 (LICENSE).
 */
package org.alchemy.oodialog;

import javax.swing.*;
import java.awt.*;
import java.awt.geom.*;
import java.awt.image.*;
import java.util.*;
import java.util.function.Function;
import java.util.regex.*;

/**
 * Implements the oodialog-web.js gdi verb contract. The Rexx layer owns DC,
 * pen, brush and font handles; each command includes its style. Only the
 * back surface is writable; publication copies completed paints to the
 * front surface. All calls, including paint and publish, are on the EDT.
 */
final class Gdi {
    static final String FS="\u001f";
    static final long MAX_PIXELS=16_777_216L;
    static final Pattern FONT=Pattern.compile("(?i)^(.*?)\\s*(\\d+(?:\\.\\d+)?)pt\\s+[\"']([^\"']+)[\"'].*$");
    static final class Surface {
        BufferedImage back,front;
        boolean dirty;
        Surface(int w,int h){resize(w,h);}
        void resize(int w,int h){
            w=Math.max(w,1);h=Math.max(h,1);
            if((long)w*h>MAX_PIXELS)throw new IllegalArgumentException("GDI surface exceeds 16 Mi pixels");
            if(back==null||back.getWidth()!=w||back.getHeight()!=h){
                back=new BufferedImage(w,h,BufferedImage.TYPE_INT_ARGB);
                front=new BufferedImage(w,h,BufferedImage.TYPE_INT_ARGB);
                dirty=false;
            }
        }
        int w(){return back.getWidth();}
        int h(){return back.getHeight();}
        boolean publish(){
            if(!dirty)return false;
            Graphics2D g=front.createGraphics();
            try{g.setComposite(AlphaComposite.Src);g.drawImage(back,0,0,null);}finally{g.dispose();}
            dirty=false;return true;
        }
        String draw(String verb,String values,String style,Font dialogFont,Function<String,BufferedImage> images){
            String[] v=values.split(FS,-1);
            String[] st=style.split(FS,-1);
            String stroke=at(st,0),dash=at(st,2),fill=at(st,3);
            float lw=(float)Math.max(1,d(at(st,1)));
            Graphics2D g=back.createGraphics();
            try{
                // Canvas uses anti-aliased paths; align odd-width strokes by
                // half a pixel and let Java2D do similarly.
                g.setRenderingHint(RenderingHints.KEY_ANTIALIASING,RenderingHints.VALUE_ANTIALIAS_ON);
                g.setRenderingHint(RenderingHints.KEY_STROKE_CONTROL,RenderingHints.VALUE_STROKE_PURE);
                g.setRenderingHint(RenderingHints.KEY_TEXT_ANTIALIASING,RenderingHints.VALUE_TEXT_ANTIALIAS_ON);
                g.setRenderingHint(RenderingHints.KEY_FRACTIONALMETRICS,RenderingHints.VALUE_FRACTIONALMETRICS_ON);
                double offset=lw%2!=0?.5:0;
                boolean pen=!dash.equals("NULL");
                switch(verb){
                    case "size":return w()+" "+h();
                    case "getPixel":return pixel(back,i(v,0),i(v,1));
                    case "extent":{
                        g.setFont(font(at(st,4),dialogFont));
                        FontMetrics fm=g.getFontMetrics();
                        return (int)Math.ceil(g.getFont().getStringBounds(at(v,0),g.getFontRenderContext()).getWidth())+" "+(fm.getAscent()+fm.getDescent());
                    }
                    case "line":{
                        if(pen){pen(g,stroke,lw,dash);g.draw(new Line2D.Double(n(v,0)+offset,n(v,1)+offset,n(v,2)+offset,n(v,3)+offset));}
                        break;
                    }
                    case "rect":{
                        Rectangle2D r=rect(v);
                        if(at(v,4).equals("1")&&brush(g,fill))g.fill(r);
                        if(pen){pen(g,stroke,lw,dash);g.draw(new Rectangle2D.Double(r.getX()+offset,r.getY()+offset,r.getWidth(),r.getHeight()));}
                        break;
                    }
                    case "arc":{
                        Rectangle2D r=rect(v);if(r.getWidth()==0||r.getHeight()==0)return "0";
                        double cx=r.getCenterX(),cy=r.getCenterY(),rx=r.getWidth()/2,ry=r.getHeight()/2;
                        boolean whole=n(v,4)==n(v,6)&&n(v,5)==n(v,7);
                        double start=whole?0:Math.toDegrees(Math.atan2((cy-n(v,5))/ry,(n(v,4)-cx)/rx));
                        double end=whole?360:Math.toDegrees(Math.atan2((cy-n(v,7))/ry,(n(v,6)-cx)/rx));
                        double sweep=whole?360:(end-start)%360;
                        if(!whole){boolean cw=at(v,9).equals("CLOCKWISE");if(cw&&sweep>0)sweep-=360;if(!cw&&sweep<0)sweep+=360;}
                        boolean pie=at(v,8).equals("1");
                        Shape shape=whole?new Ellipse2D.Double(r.getX(),r.getY(),r.getWidth(),r.getHeight()):
                            new Arc2D.Double(r,start,sweep,pie?Arc2D.PIE:Arc2D.OPEN);
                        if(pie&&brush(g,fill))g.fill(shape);
                        if(pen){pen(g,stroke,lw,dash);g.draw(shape);}
                        break;
                    }
                    case "angleArc":{
                        double x=n(v,0),y=n(v,1),r=Math.max(0,n(v,2)),start=n(v,3),sweep=n(v,4);
                        double end=Math.toRadians(start+sweep);
                        if(pen){
                            pen(g,stroke,lw,dash);
                            Path2D path=new Path2D.Double();
                            if(!at(v,5).isEmpty())path.moveTo(n(v,5),n(v,6));
                            path.append(new Arc2D.Double(x-r,y-r,r*2,r*2,start,sweep,Arc2D.OPEN),!at(v,5).isEmpty());
                            g.draw(path);
                        }
                        dirty=true;return Math.round(x+r*Math.cos(end))+" "+Math.round(y-r*Math.sin(end));
                    }
                    case "pixel":{
                        int x=i(v,0),y=i(v,1);
                        if(x>=0&&x<w()&&y>=0&&y<h())back.setRGB(x,y,color(at(v,2),Color.BLACK).getRGB());
                        break;
                    }
                    case "fillRect":if(brush(g,fill))g.fill(rect(v));break;
                    case "clear":{
                        g.setComposite(AlphaComposite.Clear);
                        if(at(v,0).isEmpty())g.fillRect(0,0,w(),h());else g.fill(rect(v));
                        break;
                    }
                    case "text":text(g,v,st,dialogFont);break;
                    case "flood":{
                        if(fill.isEmpty()||!flood(i(v,0),i(v,1),color(at(v,2),Color.BLACK),color(fill.startsWith("hatch:")?fill.substring(fill.lastIndexOf(':')+1):fill,Color.BLACK)))return "0";
                        break;
                    }
                    case "image":{
                        BufferedImage image=images.apply(at(v,0));if(image==null)return "0";
                        int sx=i(v,3),sy=i(v,4),dx=i(v,1),dy=i(v,2);
                        int w=i(v,5)==0?image.getWidth():i(v,5), h=i(v,6)==0?image.getHeight():i(v,6);
                        // Clip source, preserving destination offset for a source
                        // rectangle partly outside the bitmap.
                        int x0=Math.max(0,sx),y0=Math.max(0,sy),x1=Math.min(image.getWidth(),sx+w),y1=Math.min(image.getHeight(),sy+h);
                        if(x1>x0&&y1>y0)g.drawImage(image,dx+x0-sx,dy+y0-sy,dx+x1-sx,dy+y1-sy,x0,y0,x1,y1,null);
                        break;
                    }
                    case "scroll":scroll(g,v);break;
                    case "ownerDraw":return "1"; // widget text is suppressed by SwingRenderer, not stored on a DC
                    default:throw new UnsupportedOperationException("ooDialog Java renderer: gdi "+verb);
                }
                dirty=true;
                return "1";
            }finally{g.dispose();}
        }
        private boolean flood(int x,int y,Color border,Color fill){
            int width=w(),height=h();
            if(x<0||y<0||x>=width||y>=height)return false;
            // Each pixel is enqueued at most once. No recursive stack or
            // repeated neighbour insertion even on a completely empty canvas.
            int[] queue=new int[width*height];BitSet seen=new BitSet(width*height);
            int head=0,tail=0,pos=y*width+x;queue[tail++]=pos;seen.set(pos);
            while(head<tail){
                int p=queue[head++],px=p%width,py=p/width,rgb=back.getRGB(px,py);
                if(near(rgb,border))continue;
                back.setRGB(px,py,fill.getRGB());
                if(px>0&&!seen.get(p-1)){seen.set(p-1);queue[tail++]=p-1;}
                if(px<width-1&&!seen.get(p+1)){seen.set(p+1);queue[tail++]=p+1;}
                if(py>0&&!seen.get(p-width)){seen.set(p-width);queue[tail++]=p-width;}
                if(py<height-1&&!seen.get(p+width)){seen.set(p+width);queue[tail++]=p+width;}
            }
            return true;
        }
        private void scroll(Graphics2D g,String[] v){
            int dx=i(v,0),dy=i(v,1);
            int l=at(v,2).isEmpty()?0:Math.max(0,i(v,2)),t=at(v,2).isEmpty()?0:Math.max(0,i(v,3));
            int r=at(v,2).isEmpty()?w():Math.min(w(),i(v,4)),b=at(v,2).isEmpty()?h():Math.min(h(),i(v,5));
            int width=r-l,height=b-t;if(width<=0||height<=0)return;
            BufferedImage tmp=new BufferedImage(width,height,BufferedImage.TYPE_INT_ARGB);
            Graphics2D cg=tmp.createGraphics();try{cg.setComposite(AlphaComposite.Src);cg.drawImage(back,-l,-t,null);}finally{cg.dispose();}
            g.setComposite(AlphaComposite.Clear);g.fillRect(l,t,width,height);
            g.setComposite(AlphaComposite.Src);g.clipRect(l,t,width,height);g.drawImage(tmp,l+dx,t+dy,null);
        }
    }
    static String pixel(BufferedImage image,int x,int y){
        if(x<0||y<0||x>=image.getWidth()||y>=image.getHeight())return "-1";
        int c=image.getRGB(x,y);if((c>>>24)==0)return "-1";
        return Integer.toString(((c>>16)&255)|((c)&255)<<16|(c&0xff00));
    }
    static boolean near(int argb,Color c){
        return (argb>>>24)>40&&Math.abs(((argb>>16)&255)-c.getRed())+Math.abs(((argb>>8)&255)-c.getGreen())+Math.abs((argb&255)-c.getBlue())<150;
    }
    static String at(String[] a,int i){return i<a.length?a[i]:"";}
    static double d(String x){try{double n=Double.parseDouble(x);return Double.isFinite(n)?n:0;}catch(NumberFormatException e){return 0;}}
    static double n(String[] a,int i){return d(at(a,i));}
    static int i(String[] a,int i){return (int)Math.round(n(a,i));}
    static Rectangle2D rect(String[] v){
        return new Rectangle2D.Double(Math.min(n(v,0),n(v,2)),Math.min(n(v,1),n(v,3)),Math.abs(n(v,2)-n(v,0)),Math.abs(n(v,3)-n(v,1)));
    }
    static Color color(String v,Color fallback){
        if(v.isEmpty())return fallback;
        if(v.matches("#[0-9a-fA-F]{3}"))v="#"+v.charAt(1)+v.charAt(1)+v.charAt(2)+v.charAt(2)+v.charAt(3)+v.charAt(3);
        if(v.matches("#[0-9a-fA-F]{6}"))return Color.decode(v);
        if(v.startsWith("rgb(")&&v.endsWith(")")){String[] q=v.substring(4,v.length()-1).split(",");if(q.length==3)return new Color(Integer.parseInt(q[0].trim()),Integer.parseInt(q[1].trim()),Integer.parseInt(q[2].trim()));}
        throw new IllegalArgumentException("unsupported GDI colour "+v);
    }
    static Font font(String css,Font fallback){
        if(css.isEmpty())return fallback==null?new Font(Font.DIALOG,Font.PLAIN,12):fallback;
        Matcher m=FONT.matcher(css);
        if(!m.matches())throw new IllegalArgumentException("unsupported GDI font "+css);
        String flags=m.group(1).toLowerCase(Locale.ROOT);
        int style=(flags.contains("bold")?Font.BOLD:0)|(flags.contains("italic")?Font.ITALIC:0);
        String name=m.group(3);Font chosen=new Font(name,style,1);
        if(chosen.getFamily().equalsIgnoreCase(Font.DIALOG)&&name.matches("(?i)Courier( New)?|Consolas|Lucida Console|Monaco|Menlo|monospace"))chosen=new Font(Font.MONOSPACED,style,1);
        return chosen.deriveFont(Math.max(1f,(float)d(m.group(2))*96/72));
    }
    static void pen(Graphics2D g,String stroke,float lw,String dash){
        float[] pattern=switch(dash){case "DASH"->new float[]{6*lw,3*lw};case "DOT"->new float[]{lw,2*lw};case "DASHDOT"->new float[]{6*lw,3*lw,lw,3*lw};case "DASHDOTDOT"->new float[]{6*lw,3*lw,lw,3*lw,lw,3*lw};default->null;};
        g.setPaint(color(stroke,Color.BLACK));g.setStroke(new BasicStroke(lw,BasicStroke.CAP_ROUND,BasicStroke.JOIN_ROUND,10,pattern,0));
    }
    static boolean brush(Graphics2D g,String fill){
        if(fill.isEmpty())return false;
        if(!fill.startsWith("hatch:")){g.setPaint(color(fill,Color.BLACK));return true;}
        String[] q=fill.split(":",3);if(q.length!=3)throw new IllegalArgumentException("invalid hatch");
        BufferedImage tile=new BufferedImage(8,8,BufferedImage.TYPE_INT_ARGB);
        Graphics2D t=tile.createGraphics();
        try{
            t.setColor(color(q[2],Color.BLACK));
            switch(q[1]){
                case "HORIZONTAL"->t.drawLine(0,4,7,4);
                case "VERTICAL"->t.drawLine(4,0,4,7);
                case "CROSS"->{t.drawLine(0,4,7,4);t.drawLine(4,0,4,7);}
                case "UPDIAGONAL"->t.drawLine(0,7,7,0);
                case "DOWNDIAGONAL"->t.drawLine(0,0,7,7);
                case "DIAGCROSS"->{t.drawLine(0,7,7,0);t.drawLine(0,0,7,7);}
                default->throw new IllegalArgumentException("unknown hatch "+q[1]);
            }
        }finally{t.dispose();}
        g.setPaint(new TexturePaint(tile,new Rectangle(0,0,8,8)));return true;
    }
    static void text(Graphics2D g,String[] v,String[] st,Font fallback){
        g.setFont(font(at(st,4),fallback));
        FontMetrics fm=g.getFontMetrics();int ascent=fm.getAscent(),height=ascent+fm.getDescent();
        Set<String> align=new HashSet<>(Arrays.asList(at(st,8).split(" +")));
        double x=n(v,0),y=n(v,1);
        for(String line:at(v,2).split("\n",-1)){
            double width=g.getFont().getStringBounds(line,g.getFontRenderContext()).getWidth();
            double left=align.contains("CENTER")?x-width/2:align.contains("RIGHT")?x-width:x;
            double top=align.contains("BASELINE")?y-ascent:align.contains("BOTTOM")?y-height:y;
            if(at(st,6).equals("O")){g.setPaint(color(at(st,7),Color.WHITE));g.fill(new Rectangle2D.Double(left,top,width,height));}
            g.setPaint(color(at(st,5),Color.BLACK));g.drawString(line,(float)left,(float)(top+ascent));y+=height;
        }
    }

    /** Composites canvas fronts above ordinary Swing controls without adding an
     * input-intercepting widget. Resizing a target clears its two surfaces. */
    static final class Panel extends JPanel{
        final Map<JComponent,Surface> layers=new LinkedHashMap<>();
        BufferedImage backdrop;
        final Map<JComponent,ControlBackdrop> controlBackdrops=new IdentityHashMap<>();
        record ControlBackdrop(BufferedImage image,boolean stretch,boolean tile,boolean originallyOpaque,boolean contentFilled,boolean viewportOpaque,boolean viewOpaque){}
        boolean controlBackdrop(JComponent target,BufferedImage image,boolean stretch,boolean tile){
            // Layout, events and handles stay on the original control. A directly
            // hosted control is painted in its existing stacking order.
            if(target.getParent()!=this)return false;
            ControlBackdrop previous=controlBackdrops.get(target);
            boolean opaque=previous==null?target.isOpaque():previous.originallyOpaque();
            boolean filled=previous!=null?previous.contentFilled():target instanceof AbstractButton b&&b.isContentAreaFilled();
            boolean viewportOpaque=previous!=null?previous.viewportOpaque():target instanceof JScrollPane pane&&pane.getViewport().isOpaque();
            boolean viewOpaque=previous!=null?previous.viewOpaque():target instanceof JScrollPane pane&&pane.getViewport().getView() instanceof JComponent view&&view.isOpaque();
            controlBackdrops.put(target,new ControlBackdrop(image,stretch,tile,opaque,filled,viewportOpaque,viewOpaque));
            if(previous==null)target.addHierarchyListener(new java.awt.event.HierarchyListener(){
                public void hierarchyChanged(java.awt.event.HierarchyEvent e){
                    if((e.getChangeFlags()&java.awt.event.HierarchyEvent.PARENT_CHANGED)==0||target.getParent()==Panel.this)return;
                    ControlBackdrop old=controlBackdrops.remove(target);target.removeHierarchyListener(this);
                    if(old==null)return;
                    if(target instanceof AbstractButton b)b.setContentAreaFilled(old.contentFilled());
                    target.setOpaque(old.originallyOpaque());
                    if(target instanceof JScrollPane pane){
                        pane.getViewport().setOpaque(old.viewportOpaque());
                        if(pane.getViewport().getView() instanceof JComponent view)view.setOpaque(old.viewOpaque());
                    }
                    repaint();
                }
            });
            target.setOpaque(false);
            if(target instanceof AbstractButton button)button.setContentAreaFilled(false);
            if(target instanceof JScrollPane pane){
                pane.getViewport().setOpaque(false);
                if(pane.getViewport().getView() instanceof JComponent component)component.setOpaque(false);
            }
            repaint();return true;
        }
        // Transfer a control's decoration between supported hosts in the same
        // dialog. The old host's hierarchy listener restores the undecorated
        // peer before the new host records its original opacity.
        static void adopt(JPanel destination,JComponent target){
            if(target.getParent()==destination)return;
            ControlBackdrop saved=target.getParent() instanceof Panel old?old.controlBackdrops.get(target):null;
            destination.add(target);
            if(saved!=null&&destination instanceof Panel host)
                host.controlBackdrop(target,saved.image(),saved.stretch(),saved.tile());
        }
        static void paintBackdrop(Graphics g,BufferedImage image,boolean stretch,boolean tile,int w,int h){
            if(image==null||w<=0||h<=0)return;
            if(stretch)g.drawImage(image,0,0,Math.max(w,image.getWidth()),Math.max(h,image.getHeight()),null);   // never smaller than the picture
            else if(tile){
                // Start at the first visible tile, including partially clipped tiles.
                Rectangle clip=g.getClipBounds();if(clip==null)clip=new Rectangle(0,0,w,h);
                int iw=image.getWidth(),ih=image.getHeight(),left=Math.max(0,clip.x),top=Math.max(0,clip.y);
                for(int y=top/ih*ih;y<Math.min(h,(long)clip.y+clip.height);y+=ih)
                    for(int x=left/iw*iw;x<Math.min(w,(long)clip.x+clip.width);x+=iw)g.drawImage(image,x,y,null);
            }else g.drawImage(image,0,0,null);
        }
        boolean stretch,tile;
        Panel(){super(null);}
        Surface surface(JComponent target){
            Surface s=layers.computeIfAbsent(target,c->new Surface(c.getWidth(),c.getHeight()));
            s.resize(target.getWidth(),target.getHeight());return s;
        }
        int publish(){
            int count=0;
            for(var layer:layers.entrySet()){
                JComponent target=layer.getKey();Surface surface=layer.getValue();
                surface.resize(target.getWidth(),target.getHeight());if(surface.publish())count++;
            }
            if(count>0)repaint();
            return count;
        }
        @Override public boolean isOptimizedDrawingEnabled(){return false;}
        @Override protected boolean isPaintingOrigin(){return true;}
        @Override protected void paintComponent(Graphics g){
            super.paintComponent(g);
            paintBackdrop(g,backdrop,stretch,tile,getWidth(),getHeight());
        }
        @Override protected void paintChildren(Graphics g){
            if(controlBackdrops.isEmpty())super.paintChildren(g);
            else{
                // Swing Z-order 0 is foremost. Reuse each child's own paint so text,
                // borders, selection and native input remain on the original peer.
                for(int i=getComponentCount()-1;i>=0;i--){
                    Component child=getComponent(i);if(!child.isVisible()||child.getWidth()<=0||child.getHeight()<=0)continue;
                    Rectangle r=child.getBounds();Rectangle clip=g.getClipBounds();if(clip!=null&&!clip.intersects(r))continue;
                    Graphics copy=g.create(r.x,r.y,r.width,r.height);
                    try{
                        ControlBackdrop b=controlBackdrops.get(child);
                        if(b!=null){
                            if(b.originallyOpaque()&&child.getBackground()!=null){copy.setColor(child.getBackground());copy.fillRect(0,0,r.width,r.height);}
                            paintBackdrop(copy,b.image(),b.stretch(),b.tile(),r.width,r.height);
                        }
                        child.paint(copy);
                    }finally{copy.dispose();}
                }
            }
            for(var layer:layers.entrySet()){
                JComponent target=layer.getKey();if(target!=this&&(!target.isVisible()||!SwingUtilities.isDescendingFrom(target,this)))continue;
                Surface s=layer.getValue();s.resize(target.getWidth(),target.getHeight());
                Point p=target==this?new Point():SwingUtilities.convertPoint(target,0,0,this);
                Graphics copy=g.create(p.x,p.y,target.getWidth(),target.getHeight());
                try{copy.drawImage(s.front,0,0,null);}finally{copy.dispose();}
            }
        }
    }
    static final class StretchIcon implements Icon{
        final BufferedImage image;final JComponent target;
        StretchIcon(BufferedImage image,JComponent target){this.image=image;this.target=target;}
        public int getIconWidth(){return target.getWidth();}
        public int getIconHeight(){return target.getHeight();}
        public void paintIcon(Component c,Graphics g,int x,int y){g.drawImage(image,x,y,getIconWidth(),getIconHeight(),null);}
    }
    static final class BitmapButton extends JButton{
        BufferedImage normal,focused,pressed,disabled;
        boolean bitmap,stretch;
        Point position;
        BitmapButton(String text){super(text);}
        void setBitmaps(BufferedImage normal,BufferedImage focused,BufferedImage pressed,BufferedImage disabled,boolean stretch,boolean frame){
            this.normal=normal;this.focused=focused;this.pressed=pressed;this.disabled=disabled;this.stretch=stretch;bitmap=true;
            setName(normal==null?null:"ood-bmp");            // dev27: named when it has a picture, for tests
            setText("");setBorderPainted(frame);setContentAreaFilled(frame);setOpaque(false);repaint();
        }
        @Override protected void paintComponent(Graphics g){
            super.paintComponent(g);if(!bitmap)return;
            BufferedImage img=!isEnabled()&&disabled!=null?disabled:getModel().isPressed()&&pressed!=null?pressed:isFocusOwner()&&focused!=null?focused:normal;
            if(img==null)return;
            if(stretch)g.drawImage(img,0,0,getWidth(),getHeight(),null);
            else g.drawImage(img,position==null?(getWidth()-img.getWidth())/2:position.x,position==null?(getHeight()-img.getHeight())/2:position.y,null);
        }
    }
    private Gdi(){}
}
