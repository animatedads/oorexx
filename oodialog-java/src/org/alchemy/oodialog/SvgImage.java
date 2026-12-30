/*
 * Static SVG rasterizer for ooDialog Java. Architecture: Tom Dyer, Alchemy project.
 * Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
 * Common Public License v1.0 (LICENSE).
 */
package org.alchemy.oodialog;

import java.awt.*;
import java.awt.geom.*;
import java.awt.image.BufferedImage;
import java.io.*;
import java.util.*;
import java.util.List;
import java.util.regex.*;
import javax.xml.XMLConstants;
import javax.xml.parsers.*;
import org.w3c.dom.*;
import org.xml.sax.*;

/** Bounded, offline Java2D SVG subset. Never runs scripts or loads external resources. */
final class SvgImage {
    private static final Pattern NUMBER=Pattern.compile("[+-]?(?:[0-9]+(?:\\.[0-9]*)?|\\.[0-9]+)(?:[eE][+-]?[0-9]+)?");
    private static final Pattern TRANSFORM=Pattern.compile("([A-Za-z]+)\\s*\\(([^()]*)\\)");
    private static final Pattern CLASS=Pattern.compile("\\.([\\w-]+)\\s*\\{([^{}]*)\\}");
    private static final Set<String> INHERITED=Set.of("fill","stroke","color","fill-rule","fill-opacity","stroke-opacity","stroke-width","stroke-linecap","stroke-linejoin","stroke-miterlimit","stroke-dasharray","stroke-dashoffset","visibility");
    private final Map<String,Element> ids=new HashMap<>();
    private final Map<String,Map<String,String>> classes=new HashMap<>();
    private int budget=200000,visits=20000,width,height;
    private double pixelsLeft=256_000_000;
    private static IOException bad(String s){return new IOException("SVG: "+s);}
    static BufferedImage decode(byte[] bytes)throws IOException{
        if(bytes.length>2*1024*1024)throw bad("source exceeds 2 MiB");
        try{
            DocumentBuilderFactory f=DocumentBuilderFactory.newInstance();
            f.setNamespaceAware(true);f.setFeature(XMLConstants.FEATURE_SECURE_PROCESSING,true);
            f.setFeature("http://apache.org/xml/features/disallow-doctype-decl",true);
            f.setFeature("http://xml.org/sax/features/external-general-entities",false);
            f.setFeature("http://xml.org/sax/features/external-parameter-entities",false);
            f.setAttribute(XMLConstants.ACCESS_EXTERNAL_DTD,"");f.setAttribute(XMLConstants.ACCESS_EXTERNAL_SCHEMA,"");
            f.setXIncludeAware(false);f.setExpandEntityReferences(false);
            DocumentBuilder b=f.newDocumentBuilder();
            b.setErrorHandler(new org.xml.sax.helpers.DefaultHandler(){public void error(SAXParseException e)throws SAXException{throw e;}public void fatalError(SAXParseException e)throws SAXException{throw e;}});
            Element root=b.parse(new ByteArrayInputStream(bytes)).getDocumentElement();
            if(!tag(root).equals("svg"))throw bad("root not svg");
            return new SvgImage().render(root);
        }catch(ParserConfigurationException|SAXException|RuntimeException e){throw new IOException("SVG: invalid or unsupported document",e);}
    }
    private static String tag(Element e){return e.getLocalName()==null?e.getTagName():e.getLocalName();}
    private static List<Element> children(Element e){List<Element> out=new ArrayList<>();for(Node n=e.getFirstChild();n!=null;n=n.getNextSibling())if(n instanceof Element c)out.add(c);return out;}
    private void index(Element e,int depth)throws IOException{
        if(depth>64||--visits<0)throw bad("document too complex");
        if(e.hasAttribute("id"))ids.put(e.getAttribute("id"),e);
        if(tag(e).equals("style")){
            Matcher m=CLASS.matcher(e.getTextContent());while(m.find())classes.put(m.group(1),declarations(m.group(2)));
        }
        for(Element c:children(e))index(c,depth+1);
    }
    private static Map<String,String> declarations(String s){Map<String,String> out=new HashMap<>();for(String d:s.split(";")){int k=d.indexOf(':');if(k>0)out.put(d.substring(0,k).trim(),d.substring(k+1).trim());}return out;}
    private static String attr(Element e,String name,String def){String s=e.getAttribute(name);return s.isEmpty()?def:s;}
    private static double number(String s)throws IOException{
        try{double n=Double.parseDouble(s.trim());if(!Double.isFinite(n)||Math.abs(n)>1e7)throw bad("number out of range");return n;}catch(NumberFormatException e){throw bad("invalid number "+s);}
    }
    private static double length(String s,double basis)throws IOException{
        s=s.strip();if(s.endsWith("%"))return number(s.substring(0,s.length()-1))*basis/100;
        if(s.endsWith("px"))s=s.substring(0,s.length()-2);
        return number(s);
    }
    private static double get(Element e,String key,double def)throws IOException{return e.hasAttribute(key)?length(e.getAttribute(key),1):def;}
    private static class Scan {
        final String s;int p;Scan(String s){this.s=s;}
        void skip(){while(p<s.length()&&(Character.isWhitespace(s.charAt(p))||s.charAt(p)==','))p++;}
        boolean more(){skip();return p<s.length();}
        boolean command(){return more()&&Character.isLetter(s.charAt(p));}
        char cmd(){return s.charAt(p++);}
        double n()throws IOException{skip();Matcher m=NUMBER.matcher(s);m.region(p,s.length());if(!m.lookingAt())throw bad("expected coordinate at "+p);p=m.end();return number(m.group());}
        boolean flag()throws IOException{skip();if(p>=s.length()||(s.charAt(p)!='0'&&s.charAt(p)!='1'))throw bad("arc flag");return s.charAt(p++)=='1';}
        double[] all()throws IOException{List<Double> nums=new ArrayList<>();while(more()){if(nums.size()>100000)throw bad("coordinate limit");nums.add(n());}return nums.stream().mapToDouble(Double::doubleValue).toArray();}
    }
    private static double[] nums(String s)throws IOException{return new Scan(s).all();}
    private BufferedImage render(Element root)throws IOException{
        index(root,0);visits=20000;
        double[] v=root.hasAttribute("viewBox")?nums(root.getAttribute("viewBox")):new double[0];
        if(v.length!=0&&(v.length!=4||v[2]<=0||v[3]<=0))throw bad("viewBox");
        double w=length(attr(root,"width",v.length==4?Double.toString(v[2]):"300"),v.length==4?v[2]:300);
        double h=length(attr(root,"height",v.length==4?Double.toString(v[3]):"150"),v.length==4?v[3]:150);
        if(w<=0||h<=0||w>4096||h>4096||w*h>16_000_000)throw bad("raster dimensions");
        width=(int)Math.ceil(w);height=(int)Math.ceil(h);
        BufferedImage out=new BufferedImage(width,height,BufferedImage.TYPE_INT_ARGB);
        Graphics2D g=out.createGraphics();
        try{
            g.setRenderingHint(RenderingHints.KEY_ANTIALIASING,RenderingHints.VALUE_ANTIALIAS_ON);
            if(v.length==4){
                String aspect=attr(root,"preserveAspectRatio","xMidYMid meet").trim();
                double sx=w/v[2],sy=h/v[3];if(!aspect.equals("none")){
                    double scale=aspect.contains("slice")?Math.max(sx,sy):Math.min(sx,sy);
                    double x=aspect.contains("xMin")?0:aspect.contains("xMax")?w-v[2]*scale:(w-v[2]*scale)/2;
                    double y=aspect.contains("YMin")?0:aspect.contains("YMax")?h-v[3]*scale:(h-v[3]*scale)/2;
                    g.translate(x,y);sx=sy=scale;
                }
                g.scale(sx,sy);g.translate(-v[0],-v[1]);
            }
            draw(root,g,Map.of(),0,Collections.newSetFromMap(new IdentityHashMap<>()));
        }finally{g.dispose();}
        return out;
    }
    private static AffineTransform transform(String s)throws IOException{
        AffineTransform out=new AffineTransform();Matcher m=TRANSFORM.matcher(s);int end=0;
        while(m.find()){
            if(!s.substring(end,m.start()).matches("[\\s,]*"))throw bad("transform syntax");
            double[] a=nums(m.group(2));int n=a.length;
            switch(m.group(1)){
                case "matrix"->{if(n!=6)throw bad("matrix");out.concatenate(new AffineTransform(a));}
                case "translate"->{if(n<1||n>2)throw bad("translate");out.translate(a[0],n==2?a[1]:0);}
                case "scale"->{if(n<1||n>2)throw bad("scale");out.scale(a[0],n==2?a[1]:a[0]);}
                case "rotate"->{if(n!=1&&n!=3)throw bad("rotate");if(n==1)out.rotate(Math.toRadians(a[0]));else out.rotate(Math.toRadians(a[0]),a[1],a[2]);}
                case "skewX","skewY"->{if(n!=1)throw bad("skew");double t=Math.tan(Math.toRadians(a[0]));out.shear(m.group(1).equals("skewX")?t:0,m.group(1).equals("skewY")?t:0);}
                default->throw bad("unknown transform");
            }end=m.end();
        }
        if(!s.substring(end).matches("[\\s,]*"))throw bad("transform syntax");return out;
    }
    private Map<String,String> style(Element e,Map<String,String> parent){
        Map<String,String> a=new HashMap<>();for(String k:INHERITED)if(parent.containsKey(k))a.put(k,parent.get(k));
        for(String k:INHERITED)if(e.hasAttribute(k))a.put(k,e.getAttribute(k));
        for(String k:List.of("opacity","display","stop-color","stop-opacity","clip-path","mask","filter"))if(e.hasAttribute(k))a.put(k,e.getAttribute(k));
        for(String c:e.getAttribute("class").split("\\s+"))a.putAll(classes.getOrDefault(c,Map.of()));
        a.putAll(declarations(e.getAttribute("style")));
        for(String k:new ArrayList<>(a.keySet()))if(a.get(k).equals("inherit")){if(parent.containsKey(k))a.put(k,parent.get(k));else a.remove(k);}
        return a;
    }
    private static float alpha(String s)throws IOException{return (float)Math.max(0,Math.min(1,length(s,1)));}
    private static Color color(String s,Map<String,String> st)throws IOException{
        s=s.trim();if(s.equalsIgnoreCase("currentColor"))s=st.getOrDefault("color","black");
        if(s.startsWith("#")){
            String v=s.substring(1);if(v.length()==3||v.length()==4){StringBuilder q=new StringBuilder();for(char c:v.toCharArray())q.append(c).append(c);v=q.toString();}
            try{long n=Long.parseLong(v,16);if(v.length()==6)return new Color((int)n);if(v.length()==8)return new Color((int)((n>>>8)|((n&255)<<24)),true);}catch(NumberFormatException ignored){}
            throw bad("color "+s);
        }
        if(s.startsWith("rgb(")&&s.endsWith(")")){String[] a=s.substring(4,s.length()-1).trim().split("[,\\s]+");if(a.length!=3)throw bad("rgb");int[] q=new int[3];for(int k=0;k<3;k++)q[k]=(int)Math.round(Math.max(0,Math.min(255,length(a[k],255))));return new Color(q[0],q[1],q[2]);}
        return switch(s.toLowerCase(Locale.ROOT)){
            case "black"->Color.BLACK;case "white"->Color.WHITE;case "red"->Color.RED;case "blue"->Color.BLUE;case "green"->new Color(0,128,0);case "lime"->Color.GREEN;case "yellow"->Color.YELLOW;case "gray","grey"->Color.GRAY;case "orange"->new Color(255,165,0);case "purple"->new Color(128,0,128);case "navy"->new Color(0,0,128);case "cyan","aqua"->Color.CYAN;case "magenta","fuchsia"->Color.MAGENTA;case "transparent"->new Color(0,true);default->throw bad("color "+s);
        };
    }
    private Paint paint(String value,Map<String,String> st,Shape shape)throws IOException{
        if(value.equals("none"))return null;
        if(!value.startsWith("url("))return color(value,st);
        if(!value.matches("url\\(#[^()\\s]+\\)"))throw bad("external or complex paint reference");
        Element e=ids.get(value.substring(5,value.length()-1));
        if(e==null||!tag(e).equals("linearGradient"))throw bad("unsupported gradient");
        boolean user=attr(e,"gradientUnits","objectBoundingBox").equals("userSpaceOnUse");
        double basisX=user?width:1,basisY=user?height:1;
        double x1=length(attr(e,"x1","0%"),basisX),x2=length(attr(e,"x2","100%"),basisX);
        double y1=length(attr(e,"y1","0%"),basisY),y2=length(attr(e,"y2","0%"),basisY);
        List<Float> fractions=new ArrayList<>();List<Color> colors=new ArrayList<>();Map<String,String> gradientStyle=style(e,st);
        for(Element c:children(e))if(tag(c).equals("stop")){
            if(--budget<0)throw bad("gradient work limit");
            Map<String,String> a=style(c,gradientStyle);float off=alpha(attr(c,"offset","0"));
            Color col=color(a.getOrDefault("stop-color","black"),a);int opacity=Math.round(col.getAlpha()*alpha(a.getOrDefault("stop-opacity","1")));
            if(!fractions.isEmpty()&&off<=fractions.getLast()){if(off<fractions.getLast())off=fractions.getLast();colors.set(colors.size()-1,new Color(col.getRed(),col.getGreen(),col.getBlue(),opacity));continue;}
            fractions.add(off);colors.add(new Color(col.getRed(),col.getGreen(),col.getBlue(),opacity));
        }
        if(colors.isEmpty())return null;if(colors.size()==1||x1==x2&&y1==y2)return colors.getLast();
        AffineTransform tx=new AffineTransform();if(!user){Rectangle2D r=shape.getBounds2D();if(r.isEmpty())return colors.getLast();tx.translate(r.getX(),r.getY());tx.scale(r.getWidth(),r.getHeight());}
        tx.concatenate(transform(e.getAttribute("gradientTransform")));
        float[] f=new float[fractions.size()];for(int i=0;i<f.length;i++)f[i]=fractions.get(i);
        var cycle=switch(attr(e,"spreadMethod","pad")){case "repeat"->MultipleGradientPaint.CycleMethod.REPEAT;case "reflect"->MultipleGradientPaint.CycleMethod.REFLECT;default->MultipleGradientPaint.CycleMethod.NO_CYCLE;};
        return new LinearGradientPaint(new Point2D.Double(x1,y1),new Point2D.Double(x2,y2),f,colors.toArray(Color[]::new),cycle,MultipleGradientPaint.ColorSpaceType.SRGB,tx);
    }
    private void draw(Element e,Graphics2D parent,Map<String,String> inherited,int depth,Set<Element> active)throws IOException{
        if(depth>64||--visits<0||!active.add(e))throw bad("recursive or excessive references");
        String tag=tag(e);Graphics2D g=(Graphics2D)parent.create();
        try{
            if(Set.of("defs","style","linearGradient","stop","title","desc","metadata").contains(tag))return;
            Map<String,String> st=style(e,inherited);
            if("none".equals(st.get("display"))||"hidden".equals(st.get("visibility")))return;
            for(String k:List.of("clip-path","mask","filter"))if(st.containsKey(k)&&!st.get(k).equals("none"))throw bad("unsupported "+k);
            g.transform(transform(e.getAttribute("transform")));
            float opacity=alpha(st.getOrDefault("opacity","1"));
            if(tag.equals("svg")||tag.equals("g")||tag.equals("use")){
                // Group opacity requires isolation, not repeated alpha on overlapping shapes.
                if(opacity!=1)throw bad("group opacity not supported");
                if(tag.equals("use")){
                    String href=attr(e,"href",e.getAttributeNS("http://www.w3.org/1999/xlink","href"));
                    if(!href.startsWith("#")||!ids.containsKey(href.substring(1)))throw bad("external or missing use reference");
                    g.translate(get(e,"x",0),get(e,"y",0));draw(ids.get(href.substring(1)),g,st,depth+1,active);
                }else{
                    if(tag.equals("svg")&&depth!=0)throw bad("nested svg viewport");
                    for(Element c:children(e))draw(c,g,st,depth+1,active);
                }
                return;
            }
            Shape shape=shape(e,st);
            Rectangle2D bounds=g.getTransform().createTransformedShape(shape).getBounds2D();
            double area=Math.max(0,Math.min(width,bounds.getMaxX()+2)-Math.max(0,bounds.getMinX()-2))*Math.max(0,Math.min(height,bounds.getMaxY()+2)-Math.max(0,bounds.getMinY()-2));
            if(!Double.isFinite(area)||(pixelsLeft-=area)<0)throw bad("raster work limit");
            Paint fill=paint(st.getOrDefault("fill","black"),st,shape);
            if(fill!=null){g.setComposite(AlphaComposite.SrcOver.derive(opacity*alpha(st.getOrDefault("fill-opacity","1"))));g.setPaint(fill);g.fill(shape);}
            Paint stroke=paint(st.getOrDefault("stroke","none"),st,shape);
            float sw=(float)length(st.getOrDefault("stroke-width","1"),1);
            if(stroke!=null&&sw>0){
                int cap=switch(st.getOrDefault("stroke-linecap","butt")){case "round"->BasicStroke.CAP_ROUND;case "square"->BasicStroke.CAP_SQUARE;default->BasicStroke.CAP_BUTT;};
                int join=switch(st.getOrDefault("stroke-linejoin","miter")){case "round"->BasicStroke.JOIN_ROUND;case "bevel"->BasicStroke.JOIN_BEVEL;default->BasicStroke.JOIN_MITER;};
                float[] dash=null;String ds=st.getOrDefault("stroke-dasharray","none");if(!ds.equals("none")){double[] d=nums(ds);if(d.length>0){dash=new float[d.length*(d.length%2==0?1:2)];for(int k=0;k<dash.length;k++)dash[k]=(float)d[k%d.length];}}
                float offset=(float)length(st.getOrDefault("stroke-dashoffset","0"),1);if(dash!=null&&offset<0){float total=0;for(float d:dash)total+=d;if(total>0)offset=(offset%total+total)%total;}
                g.setComposite(AlphaComposite.SrcOver.derive(opacity*alpha(st.getOrDefault("stroke-opacity","1"))));g.setPaint(stroke);
                g.setStroke(new BasicStroke(sw,cap,join,(float)Math.max(1,number(st.getOrDefault("stroke-miterlimit","4"))),dash,offset));g.draw(shape);
            }
        }finally{g.dispose();active.remove(e);}
    }
    private Shape shape(Element e,Map<String,String> st)throws IOException{
        int rule="evenodd".equals(st.get("fill-rule"))?Path2D.WIND_EVEN_ODD:Path2D.WIND_NON_ZERO;
        return switch(tag(e)){
            case "path"->path(e.getAttribute("d"),rule);
            case "rect"->{double x=get(e,"x",0),y=get(e,"y",0),w=get(e,"width",0),h=get(e,"height",0);double rx=get(e,"rx",get(e,"ry",0)),ry=get(e,"ry",rx);if(w<0||h<0||rx<0||ry<0)throw bad("rect dimension");yield rx>0&&ry>0?new RoundRectangle2D.Double(x,y,w,h,Math.min(w,2*rx),Math.min(h,2*ry)):new Rectangle2D.Double(x,y,w,h);}
            case "circle","ellipse"->{double x=get(e,"cx",0),y=get(e,"cy",0),rx=get(e,"rx",get(e,"r",0)),ry=get(e,"ry",get(e,"r",0));if(rx<0||ry<0)throw bad("ellipse dimension");yield new Ellipse2D.Double(x-rx,y-ry,2*rx,2*ry);}
            case "line"->new Line2D.Double(get(e,"x1",0),get(e,"y1",0),get(e,"x2",0),get(e,"y2",0));
            case "polygon","polyline"->{double[] a=nums(e.getAttribute("points"));if((budget-=a.length)<0)throw bad("point complexity");if(a.length%2!=0)throw bad("points");Path2D.Double p=new Path2D.Double(rule);if(a.length>0){p.moveTo(a[0],a[1]);for(int i=2;i<a.length;i+=2)p.lineTo(a[i],a[i+1]);if(tag(e).equals("polygon"))p.closePath();}yield p;}
            default->throw bad("unsupported element "+tag(e));
        };
    }
    private Path2D.Double path(String d,int rule)throws IOException{
        Scan s=new Scan(d);Path2D.Double p=new Path2D.Double(rule);
        char cmd=0,previous=0;double x=0,y=0,mx=0,my=0,cx=0,cy=0;
        while(s.more()){
            if(--budget<0)throw bad("path complexity");
            if(s.command())cmd=s.cmd();else if(cmd==0)throw bad("missing path command");
            boolean rel=Character.isLowerCase(cmd);char c=Character.toUpperCase(cmd);
            if(previous==0&&c!='M')throw bad("path must start with moveto");
            double dx=rel?x:0,dy=rel?y:0;
            switch(c){
                case 'M'->{x=s.n()+dx;y=s.n()+dy;p.moveTo(x,y);mx=x;my=y;cmd=rel?'l':'L';}
                case 'L'->{x=s.n()+dx;y=s.n()+dy;p.lineTo(x,y);}
                case 'H'->{x=s.n()+dx;p.lineTo(x,y);}
                case 'V'->{y=s.n()+dy;p.lineTo(x,y);}
                case 'C'->{double a=s.n()+dx,b=s.n()+dy;cx=s.n()+dx;cy=s.n()+dy;x=s.n()+dx;y=s.n()+dy;p.curveTo(a,b,cx,cy,x,y);}
                case 'S'->{double a=previous=='C'||previous=='S'?2*x-cx:x,b=previous=='C'||previous=='S'?2*y-cy:y;cx=s.n()+dx;cy=s.n()+dy;x=s.n()+dx;y=s.n()+dy;p.curveTo(a,b,cx,cy,x,y);}
                case 'Q'->{cx=s.n()+dx;cy=s.n()+dy;x=s.n()+dx;y=s.n()+dy;p.quadTo(cx,cy,x,y);}
                case 'T'->{cx=previous=='Q'||previous=='T'?2*x-cx:x;cy=previous=='Q'||previous=='T'?2*y-cy:y;x=s.n()+dx;y=s.n()+dy;p.quadTo(cx,cy,x,y);}
                case 'A'->{double rx=s.n(),ry=s.n(),rot=s.n();boolean large=s.flag(),sweep=s.flag();double xx=s.n()+dx,yy=s.n()+dy;arc(p,x,y,xx,yy,rx,ry,rot,large,sweep);x=xx;y=yy;}
                case 'Z'->{p.closePath();x=mx;y=my;cmd=0;}
                default->throw bad("path command "+cmd);
            }previous=c;
        }return p;
    }
    /** Elliptic arc endpoint-to-centre conversion; render in at most quarter-turn cubic segments. */
    private static void arc(Path2D.Double p,double x,double y,double xx,double yy,double rx,double ry,double degrees,boolean large,boolean sweep){
        rx=Math.abs(rx);ry=Math.abs(ry);if(x==xx&&y==yy)return;if(rx==0||ry==0){p.lineTo(xx,yy);return;}
        double angle=Math.toRadians(degrees%360),cs=Math.cos(angle),sn=Math.sin(angle);
        double dx=(x-xx)/2,dy=(y-yy)/2,ux=cs*dx+sn*dy,uy=-sn*dx+cs*dy;
        double q=ux*ux/(rx*rx)+uy*uy/(ry*ry);if(q>1){double s=Math.sqrt(q);rx*=s;ry*=s;}
        double factor=(large==sweep?-1:1)*Math.sqrt(Math.max(0,(1-Math.min(1,q))/Math.max(q,Double.MIN_NORMAL)));
        double a=factor*rx*uy/ry,b=-factor*ry*ux/rx;
        double cx=cs*a-sn*b+(x+xx)/2,cy=sn*a+cs*b+(y+yy)/2;
        double start=Math.atan2((uy-b)/ry,(ux-a)/rx),end=Math.atan2((-uy-b)/ry,(-ux-a)/rx);
        double delta=end-start;if(sweep&&delta<0)delta+=2*Math.PI;if(!sweep&&delta>0)delta-=2*Math.PI;
        int count=Math.max(1,(int)Math.ceil(Math.abs(delta)/(Math.PI/2)));
        AffineTransform tx=new AffineTransform();tx.translate(cx,cy);tx.rotate(angle);tx.scale(rx,ry);
        for(int i=0;i<count;i++){
            double t=start+delta*i/count,u=start+delta*(i+1)/count,k=4.0/3*Math.tan((u-t)/4);
            double[] z={Math.cos(t)-k*Math.sin(t),Math.sin(t)+k*Math.cos(t),Math.cos(u)+k*Math.sin(u),Math.sin(u)-k*Math.cos(u),Math.cos(u),Math.sin(u)};
            tx.transform(z,0,z,0,3);p.curveTo(z[0],z[1],z[2],z[3],i==count-1?xx:z[4],i==count-1?yy:z[5]);
        }
    }
}
