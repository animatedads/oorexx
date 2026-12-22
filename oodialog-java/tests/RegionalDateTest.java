package org.alchemy.oodialog;

import javax.swing.*;
import java.util.Locale;
import java.util.Objects;
import static org.alchemy.oodialog.RendererTest.*;

public final class RegionalDateTest {
    static int checks;
    static void same(Object got,Object want){checks++;if(!Objects.equals(got,want))throw new AssertionError("expected "+want+" got "+got);}
    static String text(CommonControls.DateTime d){return ((JSpinner.DateEditor)d.spinner.getEditor()).getTextField().getText();}
    static String op1(SwingRenderer r,String id,String name,String... a){return op(r,"1",id,name,a);}
    static void run(Locale locale,String shortDate,String longDate,String timeText,int first,String weekday,String month)throws Exception{
        Locale.setDefault(Locale.Category.FORMAT,locale);
        try(SwingRenderer r=new SwingRenderer(true)){
            SwingUtilities.invokeAndWait(()->{
                act(r,"create",spec("1"),ctl("MONTHCALENDAR","20","",""),ctl("DATETIMEPICKER","21","",""),
                    ctl("DATETIMEPICKER","22","","LONG"),ctl("DATETIMEPICKER","23","","TIME"));
                CommonControls.Month calendar=(CommonControls.Month)r.componentForTest("1","20");
                same(op1(r,"20","mc.today","2026-12-22T00:00:00"),"2026-12-22T00:00:00");
                same(op1(r,"20","mc.set","2026-12-22T00:00:00"),"1");
                same(calendar.footer.getText(),"Today: "+shortDate);
                same(op1(r,"20","mc.firstDay"),Integer.toString(first));
                same(((JLabel)calendar.grid.getComponent(0)).getText(),weekday);
                same(calendar.title.getText(),month+" 2026");
                same(op1(r,"20","mc.get"),"2026-12-22T00:00:00");
                same(op1(r,"20","mc.firstDay","2"),"2");same(op1(r,"20","mc.firstDay"),"2");
                for(String id:new String[]{"21","22","23"})same(op1(r,id,"dtp.set","2026-12-22T15:04:05"),"1");
                CommonControls.DateTime shortPicker=(CommonControls.DateTime)r.componentForTest("1","21");
                CommonControls.DateTime longPicker=(CommonControls.DateTime)r.componentForTest("1","22");
                CommonControls.DateTime timePicker=(CommonControls.DateTime)r.componentForTest("1","23");
                same(text(shortPicker),shortDate);same(text(longPicker),longDate);
                // US JDK CLDR uses a narrow no-break space before AM/PM.
                same(text(timePicker).replace('\u202f',' ').replace('\u00a0',' '),timeText);
                same(op1(r,"21","dtp.get"),"2026-12-22T15:04:05");
                same(op1(r,"21","dtp.format","yyyy-MM-dd"),"1");same(text(shortPicker),"2026-12-22");
                same(op1(r,"21","dtp.format","MM/dd/yyyy"),"1");same(text(shortPicker),"12/22/2026");
                same(op1(r,"21","dtp.format",""),"1");same(text(shortPicker),shortDate);
                same(op1(r,"21","dtp.get"),"2026-12-22T15:04:05");
            });
        }
    }
    public static void main(String[] args)throws Exception{
        Locale old=Locale.getDefault(Locale.Category.FORMAT);
        try{
            run(Locale.UK,"22/12/2026","Tuesday, 22 December 2026","15:04:05",0,"Mon","December");
            run(Locale.US,"12/22/2026","Tuesday, December 22, 2026","3:04:05 PM",6,"Sun","December");
            run(Locale.GERMANY,"22.12.2026","Dienstag, 22. Dezember 2026","15:04:05",0,"Mo.","Dezember");
        }finally{Locale.setDefault(Locale.Category.FORMAT,old);}
        System.out.println("PASS "+checks+" regional calendar and date-time assertions");
    }
}
